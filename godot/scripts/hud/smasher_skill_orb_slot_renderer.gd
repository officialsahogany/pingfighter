extends RefCounted

const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Underlay := preload("res://scripts/hud/smasher_skill_orb_underlay_renderer.gd")
const ChosikSocketIconColorize := preload("res://scripts/characters/chosik_socket_icon_colorize.gd")
const EMPTY_FIELDS := ["positions", "equipped_count", "radius", "overlap", "painted_well"]
const SOCKET_FIELDS := ["center", "radius", "overlap", "ready_background", "ready_border"]
const ICON_FIELDS := ["texture", "rect", "ready_tint", "fill", "duration", "chosik_tint"]
const SYMBOL_FIELDS := ["center", "radius", "skill", "color", "ready"]
const READY_FIELDS := ["center", "radius", "overlap", "scale", "slot_index", "color", "static_lod"]

const SmasherSkillOrbCooldownRenderer := preload("res://scripts/hud/smasher_skill_orb_cooldown_renderer.gd")
const SmasherSkillOrbSocketRenderer := preload("res://scripts/hud/smasher_skill_orb_socket_renderer.gd")
const SmasherSkillOrbSymbolRenderer := preload("res://scripts/hud/smasher_skill_orb_symbol_renderer.gd")
const SOUL_SUMMON_ART_ID := "soul_summon_art"
const SOUL_SUMMON_ART_ICON: Texture2D = preload(
	"res://assets/sprites/skills/soul_summon_art_skill_orb_imagegen_v1.png"
)
const DALJI_VISION_CHAIN_TOP_ID := "dalji_vision_chain_top"
const DALJI_VISION_CHAIN_TOP_ICON: Texture2D = preload(
	"res://assets/sprites/skills/dalji_vision_chain_top_skill_orb_imagegen_v1.png"
)
const GAKSITAL_VISION_FAN_THROW_ID := "gaksital_vision_fan_throw"
# TEMP placeholder: this directly reuses the boss projectile until dedicated
# Gaksital Vision skill/manual icon art is commissioned.
const GAKSITAL_VISION_FAN_THROW_ICON: Texture2D = preload(
	"res://assets/sprites/stage1/gaksital/gaksital_fan_projectile_imagegen_v1.png"
)
const CHEONGRINGWI_VISION_DRAGON_TORRENT_ID := "cheongringwi_vision_dragon_torrent"
const CHEONGRINGWI_VISION_DRAGON_TORRENT_ICON: Texture2D = preload(
	"res://assets/sprites/skills/cheongringwi_vision_earth_vein_quake_skill_orb_imagegen_v1.png"
)
const YEONMYO_VISION_BONGHONGWE_ID := "yeonmyo_vision_bonghongwe"
const YEONMYO_VISION_BONGHONGWE_ICON: Texture2D = preload(
	"res://assets/sprites/skills/yeonmyo_vision_bonghongwe_skill_orb_imagegen_v1.png"
)
const MOLEWANG_VISION_TUNNEL_RAID_ID := "molewang_vision_tunnel_raid"
const MOLEWANG_VISION_TUNNEL_RAID_ICON: Texture2D = preload(
	"res://assets/sprites/skills/molewang_vision_tunnel_raid_skill_orb_watercolor_unified_v1.png"
)

const TEXTURE_ORB_EDGE_FILL_EXTRA := 2.0
# 피드백26-2: 근두운비행 진입/착지 때 초식 슬롯이 동전처럼 뒤집힌다(아이콘 가로폭 |cos(π·t)|, 반환점에서 면이 바뀜).
const FLIP_MIN_WIDTH_RATIO := 0.04
const TEXTURE_ORB_Y_NUDGE := -1.0
const STOWED_DURATION_ICON_MODULATE := Color(0.34, 0.34, 0.34, 0.76)

var cooldown_renderer: Object = SmasherSkillOrbCooldownRenderer.new()
var socket_renderer: Object = SmasherSkillOrbSocketRenderer.new()
var symbol_renderer: Object = SmasherSkillOrbSymbolRenderer.new()


func draw(
	canvas: CanvasItem,
	_center: Vector2,
	icon_radius: float,
	positions: Array[Vector2],
	t: float,
	scale_factor: float,
	context: Dictionary
) -> void:
	if RetainedHud.is_active(canvas) and positions.size() <= 8:
		_draw_retained(canvas, icon_radius, positions, t, scale_factor, context)
		return
	# A non-prepared/oversized fixture retains the original immediate route.
	var equipped_skills: Array = context.get("equipped_skills", [])
	var equipped_count: int = min(equipped_skills.size(), positions.size())
	var socket_overlap: float = float(context.get("socket_overlap", 1.0))

	_draw_empty_slots(canvas, positions, equipped_count, icon_radius, socket_overlap, Underlay.has_painted_well(context))

	var time_now: int = Time.get_ticks_msec()
	var special_gauge: float = float(context.get("special_gauge", 0.0))
	var skill_costs: Dictionary = context.get("skill_costs", {})
	var skill_colors: Dictionary = context.get("skill_colors", {})
	var skill_icons: Dictionary = context.get("skill_icons", {})
	var skill_state: Object = context.get("skill_state", null)
	var cooldown_seconds: Dictionary = context.get("cooldown_seconds", {})
	var pillar_drawer: Object = context.get("pillar_drawer", null)
	var static_hud_lod := bool(context.get("pillar_hud_static_lod", false))
	var duration_pool_fill_ratios: Dictionary = _get_dictionary(
		context.get("skill_duration_pool_fill_ratios", {})
	)
	var skill_icon_tints: Dictionary = _get_dictionary(context.get("skill_icon_tints", {}))

	for i in range(equipped_count):
		var skill_name: String = str(equipped_skills[i])
		var duration_fill_active: bool = skill_name == SOUL_SUMMON_ART_ID and bool(context.get("duration_fill_active", false))
		var slot_pos: Vector2 = positions[i]
		var skill_color: Color = skill_colors.get(skill_name, Color.WHITE)
		var cooldown_ratio: float = _get_cooldown_remaining(skill_state, skill_name, time_now, cooldown_seconds, context)
		var is_on_cooldown: bool = cooldown_ratio > 0.0
		var is_active: bool = (
			special_gauge >= float(skill_costs.get(skill_name, 0.0))
			and not is_on_cooldown
			and _is_activation_condition_met(skill_name, context)
			and not duration_fill_active
		)

		var activation_elapsed: int = _update_activation_state(skill_state, skill_name, is_active, time_now)
		var symbol_animate: bool = is_active and activation_elapsed < 400 and not static_hud_lod
		if symbol_animate:
			var progress: float = float(activation_elapsed) / 400.0
			socket_renderer.draw_activation_flash(canvas, slot_pos, icon_radius, scale_factor, progress, skill_color)

		var bg_color: Color
		var border_color: Color
		if is_active:
			bg_color = Color(skill_color.r, skill_color.g, skill_color.b, 200.0 / 255.0)
			border_color = Color.WHITE
		else:
			bg_color = Color(skill_color.r / 3.0, skill_color.g / 3.0, skill_color.b / 3.0, 150.0 / 255.0)
			border_color = Color(80.0 / 255.0, 80.0 / 255.0, 80.0 / 255.0, 180.0 / 255.0)
		socket_renderer.draw_socket(canvas, slot_pos, icon_radius, socket_overlap, bg_color, border_color)

		if is_active and not is_on_cooldown:
			socket_renderer.draw_ready_glow(
				canvas,
				slot_pos,
				icon_radius + socket_overlap * scale_factor,
				t,
				float(i) * 0.6,
				skill_color,
				static_hud_lod
			)

		var icon_texture: Texture2D = _resolve_skill_icon_texture(skill_name, skill_icons)
		var icon_size: float = icon_radius * 2.0 + 2.0 * scale_factor
		if icon_texture != null:
			var duration_fill_ratio := -1.0
			if (
				skill_name == SOUL_SUMMON_ART_ID
				and duration_pool_fill_ratios.has(skill_name)
			):
				duration_fill_ratio = clampf(
					float(duration_pool_fill_ratios.get(skill_name, 0.0)),
					0.0,
					1.0
				)
			var modulate: Color
			if duration_fill_ratio >= 0.0:
				# The guardian body is hidden while stowed, but its duration owner is
				# still live. Keep the full icon dim and reveal the real recovered pool
				# from bottom to top; the existing ready glow marks the 30% Ctrl gate.
				modulate = Color.WHITE if duration_fill_active else STOWED_DURATION_ICON_MODULATE
			else:
				modulate = Color.WHITE if is_active else Color(0.45, 0.45, 0.45, 0.78)
			var texture_size: float = icon_size + TEXTURE_ORB_EDGE_FILL_EXTRA * scale_factor
			var texture_rect := flip_rect(Rect2(
				slot_pos - Vector2(texture_size, texture_size) * 0.5 + Vector2(0.0, TEXTURE_ORB_Y_NUDGE * scale_factor),
				Vector2(texture_size, texture_size)
			), flip_width_ratio(context))
			var chosik_tint := get_icon_tint(skill_icon_tints, skill_name)
			if ChosikSocketIconColorize.is_colorize_tint(chosik_tint):
				_draw_chosik_tinted_skill_icon(
					canvas,
					icon_texture,
					texture_rect,
					modulate,
					duration_fill_ratio,
					duration_fill_active,
					chosik_tint
				)
			else:
				_draw_skill_icon_texture(
					canvas,
					icon_texture,
					texture_rect,
					modulate,
					duration_fill_ratio,
					duration_fill_active
				)
		else:
			symbol_renderer.draw(canvas, slot_pos, icon_radius, skill_name, skill_color, is_active)

		if is_on_cooldown:
			cooldown_renderer.draw(
				canvas,
				slot_pos,
				icon_radius + socket_overlap * scale_factor,
				cooldown_ratio,
				pillar_drawer,
				static_hud_lod
			)


# 초식 소켓 강화 색 변화(초식별 물들이기 색, chosik_socket_icon_colorize.gd). 없으면 흰색(원본).
static func get_icon_tint(tints: Dictionary, skill_name: String) -> Color:
	var value: Variant = tints.get(skill_name, null)
	return value if value is Color else Color.WHITE


func _draw_skill_icon_texture(
	canvas: CanvasItem,
	icon_texture: Texture2D,
	texture_rect: Rect2,
	modulate: Color,
	duration_fill_ratio: float,
	duration_fill_active: bool = false
) -> void:
	canvas.draw_texture_rect(icon_texture, texture_rect, false, modulate)
	_draw_skill_icon_overlay(canvas, icon_texture, texture_rect, duration_fill_ratio, duration_fill_active)


# 초식 소켓 강화로 물든 구슬 아이콘(원본 + 밝기 사본, chosik_socket_icon_colorize.gd).
func _draw_chosik_tinted_skill_icon(
	canvas: CanvasItem,
	icon_texture: Texture2D,
	texture_rect: Rect2,
	modulate: Color,
	duration_fill_ratio: float,
	duration_fill_active: bool,
	chosik_tint: Color
) -> void:
	ChosikSocketIconColorize.draw_texture_rect(canvas, icon_texture, texture_rect, modulate, chosik_tint)
	_draw_skill_icon_overlay(canvas, icon_texture, texture_rect, duration_fill_ratio, duration_fill_active)


func _draw_skill_icon_overlay(canvas: CanvasItem, icon_texture: Texture2D, texture_rect: Rect2, duration_fill_ratio: float, duration_fill_active: bool) -> void:
	var overlay_ratio: float = 1.0 - duration_fill_ratio if duration_fill_active else duration_fill_ratio
	if overlay_ratio <= 0.0:
		return
	var fill_rects := build_bottom_up_fill_rects(
		texture_rect,
		icon_texture.get_size(),
		overlay_ratio
	)
	if fill_rects.is_empty():
		return
	if duration_fill_active:
		# Active life remains bright below the depleted top shadow. Reuse the
		# same region draw as the stowed bottom-up recovery fill.
		var destination: Rect2 = fill_rects.destination
		var source: Rect2 = fill_rects.source
		destination.position.y = texture_rect.position.y
		source.position.y = 0.0
		fill_rects.destination = destination
		fill_rects.source = source
	canvas.draw_texture_rect_region(
		icon_texture,
		fill_rects.get("destination", Rect2()),
		fill_rects.get("source", Rect2()),
		STOWED_DURATION_ICON_MODULATE if duration_fill_active else Color.WHITE
	)


func build_bottom_up_fill_rects(
	texture_rect: Rect2,
	texture_size: Vector2,
	fill_ratio: float
) -> Dictionary:
	var clamped_ratio := clampf(fill_ratio, 0.0, 1.0)
	if (
		clamped_ratio <= 0.0
		or texture_rect.size.x <= 0.0
		or texture_rect.size.y <= 0.0
		or texture_size.x <= 0.0
		or texture_size.y <= 0.0
	):
		return {}
	var destination_height := texture_rect.size.y * clamped_ratio
	var source_height := texture_size.y * clamped_ratio
	return {
		"destination": Rect2(
			Vector2(texture_rect.position.x, texture_rect.end.y - destination_height),
			Vector2(texture_rect.size.x, destination_height)
		),
		"source": Rect2(
			Vector2(0.0, texture_size.y - source_height),
			Vector2(texture_size.x, source_height)
		),
	}


func _resolve_skill_icon_texture(skill_name: String, skill_icons: Dictionary) -> Texture2D:
	var mapped_texture: Variant = skill_icons.get(skill_name, null)
	if mapped_texture is Texture2D:
		return mapped_texture as Texture2D
	# Soul Summoning Art is shared by all five characters, while Optimus and
	# Blacksmith intentionally have no character-specific battle icon map.
	# Keep the accepted PNG ahead of the procedural symbol for those live HUDs.
	if skill_name == SOUL_SUMMON_ART_ID:
		return SOUL_SUMMON_ART_ICON
	if skill_name == DALJI_VISION_CHAIN_TOP_ID:
		return DALJI_VISION_CHAIN_TOP_ICON
	if skill_name == GAKSITAL_VISION_FAN_THROW_ID:
		return GAKSITAL_VISION_FAN_THROW_ICON
	if skill_name == CHEONGRINGWI_VISION_DRAGON_TORRENT_ID:
		return CHEONGRINGWI_VISION_DRAGON_TORRENT_ICON
	if skill_name == YEONMYO_VISION_BONGHONGWE_ID:
		return YEONMYO_VISION_BONGHONGWE_ICON
	if skill_name == MOLEWANG_VISION_TUNNEL_RAID_ID:
		return MOLEWANG_VISION_TUNNEL_RAID_ICON
	return null


func _get_cooldown_remaining(
	skill_state: Object,
	skill_name: String,
	time_now: int,
	cooldown_seconds: Dictionary,
	context: Dictionary = {}
) -> float:
	var cooldown_ratios: Dictionary = _get_dictionary(context.get("skill_cooldown_remaining_ratios", {}))
	if cooldown_ratios.has(skill_name):
		return clamp(float(cooldown_ratios.get(skill_name, 0.0)), 0.0, 1.0)
	if skill_state != null and skill_state.has_method("get_cooldown_remaining"):
		return skill_state.get_cooldown_remaining(skill_name, time_now, float(cooldown_seconds.get(skill_name, 0.0)))
	return 0.0


func _update_activation_state(skill_state: Object, skill_name: String, is_active: bool, time_now: int) -> int:
	if skill_state != null and skill_state.has_method("update_activation_state"):
		return int(skill_state.update_activation_state(skill_name, is_active, time_now))
	return 100000


func _is_activation_condition_met(skill_name: String, context: Dictionary) -> bool:
	var nimbus_context := _get_dictionary(context.get("nimbus_ride", {}))
	if bool(nimbus_context.get("airborne", false)) and skill_name in ["plasma", "warp_gate"]:
		return false
	var ready_overrides: Dictionary = _get_dictionary(context.get("skill_ready_overrides", {}))
	if ready_overrides.has(skill_name):
		return bool(ready_overrides.get(skill_name, false))
	if skill_name == "cleanse":
		return bool(context.get("cleanse_status_active", false))
	return true


func _get_dictionary(value: Variant) -> Dictionary:
	if value is Dictionary:
		return value
	return {}


# 동전 뒤집기 가로 비율(1 = 평소). nimbus_ride.card_flip_progress 가 0..1 일 때만 좁아진다.
static func flip_width_ratio(context: Dictionary) -> float:
	var nimbus_value: Variant = context.get("nimbus_ride", {})
	if not (nimbus_value is Dictionary):
		return 1.0
	var progress := float((nimbus_value as Dictionary).get("card_flip_progress", -1.0))
	if progress < 0.0 or progress > 1.0:
		return 1.0
	return maxf(FLIP_MIN_WIDTH_RATIO, absf(cos(PI * progress)))


static func flip_rect(rect: Rect2, ratio: float) -> Rect2:
	if ratio >= 1.0:
		return rect
	var center := rect.get_center()
	var size := Vector2(rect.size.x * ratio, rect.size.y)
	return Rect2(center - size * 0.5, size)


func _draw_retained(canvas: CanvasItem, icon_radius: float, positions: Array[Vector2], t: float, sf: float, context: Dictionary) -> void:
	var equipped: Array = context.get("equipped_skills", [])
	var count := mini(equipped.size(), positions.size())
	var overlap := float(context.get("socket_overlap", 1.0))
	var static_lod := bool(context.get("pillar_hud_static_lod", false))
	var painted_well := Underlay.has_painted_well(context)
	var empty_key: Array = [positions, count, icon_radius, overlap, painted_well]
	if not RetainedHud.reuse(canvas, 8, empty_key, EMPTY_FIELDS):
		RetainedHud.dispatch(canvas, 8, Callable(self, "_draw_empty_slots"), [positions, count, icon_radius, overlap, painted_well], empty_key)
	var now := Time.get_ticks_msec()
	var gauge := float(context.get("special_gauge", 0.0))
	var costs: Dictionary = context.get("skill_costs", {})
	var colors: Dictionary = context.get("skill_colors", {})
	var icons: Dictionary = context.get("skill_icons", {})
	var state: Object = context.get("skill_state", null)
	var cooldowns: Dictionary = context.get("cooldown_seconds", {})
	var drawer: Object = context.get("pillar_drawer", null)
	var pools: Dictionary = _get_dictionary(context.get("skill_duration_pool_fill_ratios", {}))
	var icon_tints: Dictionary = _get_dictionary(context.get("skill_icon_tints", {}))
	var flip_ratio := flip_width_ratio(context)
	for index in range(count):
		var skill := str(equipped[index])
		var duration_active := skill == SOUL_SUMMON_ART_ID and bool(context.get("duration_fill_active", false))
		var pos: Vector2 = positions[index]
		var color: Color = colors.get(skill, Color.WHITE)
		var cooldown := _get_cooldown_remaining(state, skill, now, cooldowns, context)
		var active := gauge >= float(costs.get(skill, 0.0)) and cooldown <= 0.0 and _is_activation_condition_met(skill, context) and not duration_active
		var elapsed := _update_activation_state(state, skill, active, now)
		var base := 10 + index * 6
		if active and elapsed < 400 and not static_lod:
			RetainedHud.dispatch(canvas, base, Callable(socket_renderer, "draw_activation_flash"), [pos, icon_radius, sf, float(elapsed) / 400.0, color], [], true)
		var bg := Color(color.r, color.g, color.b, 200.0 / 255.0) if active else Color(color.r / 3.0, color.g / 3.0, color.b / 3.0, 150.0 / 255.0)
		var border := Color.WHITE if active else Color(80.0 / 255.0, 80.0 / 255.0, 80.0 / 255.0, 180.0 / 255.0)
		var socket_args: Array = [pos, icon_radius, overlap, bg, border]
		if not RetainedHud.reuse(canvas, base + 1, socket_args, SOCKET_FIELDS):
			RetainedHud.dispatch(canvas, base + 1, Callable(socket_renderer, "draw_socket"), socket_args, socket_args)
		if active:
			var ready_host := RetainedHud.find_host(canvas)
			ready_host.layers[base + 2].key_fields = READY_FIELDS
			RetainedHud.dispatch(canvas, base + 2, Callable(socket_renderer, "draw_ready_glow"), [pos, icon_radius + overlap * sf, t, float(index) * 0.6, color, static_lod], [pos, icon_radius, overlap, sf, index, color, static_lod], not static_lod)
		var texture := _resolve_skill_icon_texture(skill, icons)
		if texture != null:
			var fill := clampf(float(pools.get(skill, 0.0)), 0.0, 1.0) if skill == SOUL_SUMMON_ART_ID and pools.has(skill) else -1.0
			var tint: Color
			if fill >= 0.0:
				tint = Color.WHITE if duration_active else STOWED_DURATION_ICON_MODULATE
			else:
				tint = Color.WHITE if active else Color(0.45, 0.45, 0.45, 0.78)
			var size := icon_radius * 2.0 + (2.0 + TEXTURE_ORB_EDGE_FILL_EXTRA) * sf
			var rect := flip_rect(Rect2(pos - Vector2.ONE * size * 0.5 + Vector2(0.0, TEXTURE_ORB_Y_NUDGE * sf), Vector2.ONE * size), flip_ratio)
			var icon_args: Array = [texture, rect, tint, -1.0, false]
			var icon_method := "_draw_skill_icon_texture"
			var chosik_tint := get_icon_tint(icon_tints, skill)
			if ChosikSocketIconColorize.is_colorize_tint(chosik_tint):
				icon_args.append(chosik_tint)
				icon_method = "_draw_chosik_tinted_skill_icon"
			if not RetainedHud.reuse(canvas, base + 3, icon_args, ICON_FIELDS):
				RetainedHud.dispatch(canvas, base + 3, Callable(self, icon_method), icon_args, icon_args)
			if fill >= 0.0:
				RetainedHud.dispatch(canvas, base + 4, Callable(self, "_draw_skill_icon_overlay"), [texture, rect, fill, duration_active], [], true)
		else:
			var symbol_args: Array = [pos, icon_radius, skill, color, active]
			if not RetainedHud.reuse(canvas, base + 3, symbol_args, SYMBOL_FIELDS):
				RetainedHud.dispatch(canvas, base + 3, Callable(symbol_renderer, "draw"), symbol_args, symbol_args)
		if cooldown > 0.0:
			RetainedHud.dispatch(canvas, base + 5, Callable(cooldown_renderer, "draw"), [pos, icon_radius + overlap * sf, cooldown, drawer, static_lod], [], true)


func _draw_empty_slots(canvas: CanvasItem, positions: Array[Vector2], count: int, radius: float, overlap: float, painted_well: bool = false) -> void:
	# The opaque ink-teal lining already covers the connectors in the underlay.
	# Do not bury its subtle texture under the legacy charcoal empty-slot disk.
	if painted_well:
		return
	for index in range(count, positions.size()):
		socket_renderer.draw_socket(canvas, positions[index], radius, overlap, Color(40.0 / 255.0, 40.0 / 255.0, 45.0 / 255.0, 180.0 / 255.0), Color(60.0 / 255.0, 60.0 / 255.0, 65.0 / 255.0, 200.0 / 255.0))
