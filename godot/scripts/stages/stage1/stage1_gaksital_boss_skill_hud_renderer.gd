extends RefCounted

const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const RetainedHud := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const CHROME_FIELDS := ["renderer","rect","scale","font","language","marker_texture","marker_visible","marker_intensity","ready","active","used"]

const Tray := preload("res://scripts/stages/common/boss_skill_card_tray_drawer.gd")

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const LingpetRailCard := preload("res://scripts/stages/common/lingpet_rail_card.gd")
const Stage1DaljiBossSkillHudUtils := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_utils.gd")
const Stage1GaksitalBossSkillHudAssets := preload("res://scripts/stages/stage1/stage1_gaksital_boss_skill_hud_assets.gd")

const FAN_THROW_SKILLCARD_TEXTURE_PATH := Stage1GaksitalBossSkillHudAssets.FAN_THROW_SKILLCARD_TEXTURE_PATH
const FAN_WIND_SKILLCARD_TEXTURE_PATH := Stage1GaksitalBossSkillHudAssets.FAN_WIND_SKILLCARD_TEXTURE_PATH
const SIDE_STRIP_BASE := 2.0

var _skillcard_texture: Texture2D = null
var _fan_wind_skillcard_texture: Texture2D = null
var hud_obstacle_rects: Dictionary = {}
var _queue_positions := {}
var _card_fills := {}
var _prewarm_skillcard_done := false


func prewarm_assets() -> void:
	Tray.prewarm()
	while not prewarm_assets_step():
		pass


func reset() -> void:
	_queue_positions.clear()
	hud_obstacle_rects.clear()
	_card_fills.clear()


func prewarm_assets_step() -> bool:
	if _prewarm_skillcard_done:
		return true
	_get_skillcard_texture("fan_throw")
	_get_skillcard_texture("fan_wind")
	_prewarm_skillcard_done = true
	return true


func get_debug_card_metrics(pillar_width: float) -> Dictionary:
	return BossSkillCardHudSpec.get_card_metrics(pillar_width)


func build_card_layout(context: Dictionary) -> Dictionary:
	if not bool(context.get("stage1_gaksital_boss_skill_hud_active", false)):
		return {}
	var skills: Array = Stage1DaljiBossSkillHudUtils.get_array(context.get("stage1_gaksital_boss_skill_hud_skills", []))
	if skills.is_empty():
		return {}
	var view_size: Vector2 = Stage1DaljiBossSkillHudUtils.as_vector2(context.get("view_size", Vector2.ZERO), Vector2.ZERO)
	var game_offset: Vector2 = Stage1DaljiBossSkillHudUtils.as_vector2(context.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var game_size: Vector2 = Stage1DaljiBossSkillHudUtils.as_vector2(context.get("game_size", Vector2.ZERO), Vector2.ZERO)
	if view_size.x <= 0.0 or view_size.y <= 0.0 or game_size.y <= 0.0:
		return {}

	var entries := _skill_entries(skills)
	if entries.is_empty():
		return {}
	entries.sort_custom(Callable(self, "_sort_entries"))

	var pillar_w: float = BossSkillCardHudSpec.get_card_pillar_width(game_offset, game_size)
	var pillar_h: float = max(0.0, game_size.y)
	if pillar_w < BossSkillCardHudSpec.CARD_MIN_SIZE.x + 4.0 or pillar_h < BossSkillCardHudSpec.CARD_MIN_SIZE.y:
		return {}
	var avoid_rect: Rect2 = Stage1DaljiBossSkillHudUtils.as_rect2(context.get("boss_skill_card_avoid_rect", context.get("commando_firearm_panel_rect", Rect2())), Rect2())
	var metrics: Dictionary = BossSkillCardHudSpec.get_card_metrics(pillar_w)
	metrics = BossSkillCardHudSpec.fit_tray_card_metrics(metrics, context, entries.size(), avoid_rect)
	var scale_factor: float = float(metrics.get("scale_factor", 1.0))
	var card_size: Vector2 = Stage1DaljiBossSkillHudUtils.as_vector2(metrics.get("card_size", Vector2(34.0, 10.0)), Vector2(34.0, 10.0))
	var card_gap: float = float(metrics.get("card_gap", 2.0))
	var margin_x: float = float(metrics.get("margin_x", 3.0))
	var margin_y: float = float(metrics.get("margin_y", 5.0))
	var total_h: float = float(entries.size()) * (card_size.y + card_gap) - card_gap
	var card_x: float = max(1.0, pillar_w - card_size.x - margin_x)
	var start_y: float = BossSkillCardHudSpec.resolve_tray_stack_start_y(
		game_offset,
		pillar_h,
		total_h,
		margin_y,
		card_x,
		card_size.x,
		scale_factor,
		avoid_rect, float(metrics.tray_cap_width), BossSkillCardHudSpec.is_wide(context)
	)
	card_x -= card_size.x * BossSkillCardHudSpec.TRAY_CARD_SHIFT
	if BossSkillCardHudSpec.is_wide(context):
		card_x = BossSkillCardHudSpec.get_wide_card_x(context, card_size.x)
	var rects := []
	for i in range(entries.size()):
		rects.append(Rect2(
			Vector2(card_x, start_y + float(i) * (card_size.y + card_gap)),
			card_size
		))
	return {
		"entries": entries,
		"rects": rects,
		"stack_rect": Stage1DaljiBossSkillHudUtils.union_rects(rects),
		"scale_factor": scale_factor,
	}


func draw(canvas: CanvasItem, context: Dictionary) -> void:
	var started := RetainedHud.begin_submit(canvas)
	RetainedHud.begin_boss(canvas)
	_draw_hud(canvas, context)
	RetainedHud.end_submit(canvas, started)


func _draw_hud(canvas: CanvasItem, context: Dictionary) -> void:
	if canvas == null or int(context.get("current_stage", 1)) != 1:
		return
	var layout: Dictionary = build_card_layout(context)
	if layout.is_empty():
		_prune_queue_positions([])
		return
	var entries: Array = Stage1DaljiBossSkillHudUtils.get_array(layout.get("entries", []))
	var rects: Array = Stage1DaljiBossSkillHudUtils.get_array(layout.get("rects", []))
	if entries.is_empty() or rects.size() < entries.size():
		return
	var scale_factor: float = float(layout.get("scale_factor", 1.0))
	var view_size: Vector2 = Stage1DaljiBossSkillHudUtils.as_vector2(context.get("view_size", Vector2.ZERO), Vector2.ZERO)
	var game_offset: Vector2 = Stage1DaljiBossSkillHudUtils.as_vector2(context.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var game_size: Vector2 = context.get("game_size", Vector2.ZERO)
	var pillar_w: float = BossSkillCardHudSpec.get_card_pillar_width(game_offset, game_size)
	var time_seconds: float = float(context.get("time_seconds", Time.get_ticks_msec() / 1000.0))
	var mouse_pos: Vector2 = BossSkillCardHudSpec.get_mouse_position(canvas)
	var hovered_skill: Dictionary = {}
	var hovered_rect := Rect2()
	Tray.draw_stack(canvas, context, BossSkillCardHudSpec.get_stack_rect(rects))

	for i in range(entries.size()):
		var entry: Dictionary = entries[i]
		var target_rect: Rect2 = Stage1DaljiBossSkillHudUtils.as_rect2(rects[i], Rect2())
		var target_y: float = target_rect.position.y
		var key: String = str(entry.get("id", "skill_%d" % i))
		var motion: Dictionary = BossSkillCardHudSpec.advance_card_shuffle(
			_queue_positions, key, target_rect.position.x, target_y, scale_factor, time_seconds
		)
		var card_rect := Rect2(Vector2(float(motion.get("x", target_rect.position.x)), round(float(motion.get("y", target_y)))), target_rect.size)
		hud_obstacle_rects[key] = card_rect
		_draw_card(canvas, card_rect, entry, scale_factor, time_seconds)
		if card_rect.has_point(mouse_pos):
			hovered_skill = entry
			hovered_rect = card_rect
	_prune_queue_positions(entries)
	if not hovered_skill.is_empty():
		BossSkillCardHudSpec.draw_skill_tooltip(
			canvas,
			hovered_skill,
			hovered_rect,
			view_size,
			pillar_w,
			_get_tooltip_info(hovered_skill),
			scale_factor,
			{"meta_separator": " / "}
		)


func _draw_card(canvas: CanvasItem, rect: Rect2, skill: Dictionary, scale_factor: float, time_seconds: float) -> void:
	if LingpetRailCard.is_lingpet_skill(skill):
		LingpetRailCard.draw_card(canvas, rect, skill, scale_factor, time_seconds)
		return
	var status: String = str(skill.get("status", "charging"))
	var ready: bool = bool(skill.get("ready", false)) or status == "ready"
	var active: bool = status == "casting"
	var used: bool = status == "used" or bool(skill.get("used", false))
	var progress: float = clamp(float(skill.get("progress", 0.0)), 0.0, 1.0)
	var flash: float = clamp(float(skill.get("flash", 0.0)), 0.0, 1.0)
	var skill_color: Color = Stage1DaljiBossSkillHudUtils.as_color(
		skill.get("color", Color(0.92, 0.24, 0.16, 1.0)),
		Color(0.92, 0.24, 0.16, 1.0)
	)
	var fill_ratio: float = 1.0 if active or ready else progress
	if used:
		fill_ratio = 0.0
	fill_ratio = BossSkillCardHudSpec.advance_card_fill(
		_card_fills, str(skill.get("id", "")), fill_ratio, time_seconds
	)
	var state: Dictionary = {"ready": ready, "active": active, "used": used, "flash": flash, "skill_color": skill_color, "fill_ratio": fill_ratio}
	if not RetainedHud.is_active(canvas):
		_draw_card_parts(canvas, rect, skill, scale_factor, time_seconds, state, 0)
		_draw_card_parts(canvas, rect, skill, scale_factor, time_seconds, state, 1)
		return
	var base := RetainedHud.take_boss_slots(canvas, 2, "boss_" + str(skill.get("id", "")))
	var host := RetainedHud.find_host(canvas)
	host.layers[base].set_retained_origin(rect.position)
	host.layers[base + 1].set_retained_origin(rect.position)
	# Queue slide is a CanvasItem transform; chrome commands stay in local space.
	rect = Rect2(Vector2.ZERO, rect.size)
	var chrome_key: Array = [self, rect, scale_factor, ThemeDB.fallback_font, LanguageSettings.get_language(), (BossSkillCardHudSpec.get_trigger_marker_texture() if BossSkillCardHudSpec.should_draw_trigger_marker(skill) else null), BossSkillCardHudSpec.should_draw_trigger_marker(skill), BossSkillCardHudSpec.get_trigger_marker_intensity(skill), ready, active, used]
	var tail_animated: bool = active or ready
	var reuse_chrome := not tail_animated and RetainedHud.reuse(canvas, base + 1, chrome_key, CHROME_FIELDS)
	var fill_key: Array = [self, rect, scale_factor, ready, active, used, flash, skill_color, fill_ratio, skill.get("id"), _get_skillcard_texture(str(skill.get("id", "")))]
	if active or ready:
		fill_key.append(time_seconds)
	if not RetainedHud.reuse(canvas, base, fill_key):
		RetainedHud.dispatch(canvas, base, Callable(self, "_draw_card_parts"), [rect, skill, scale_factor, time_seconds, state, 0], fill_key, true)
	if not reuse_chrome:
		RetainedHud.dispatch(canvas, base + 1, Callable(self, "_draw_card_parts"), [rect, skill, scale_factor, time_seconds, state, 1], chrome_key, tail_animated)


func _draw_card_parts(canvas: CanvasItem, rect: Rect2, skill: Dictionary, scale_factor: float, time_seconds: float, state: Dictionary, part: int) -> void:
	var ready: bool = state["ready"]
	var active: bool = state["active"]
	var used: bool = state["used"]
	var flash: float = state["flash"]
	var skill_color: Color = state["skill_color"]
	var fill_ratio: float = state["fill_ratio"]
	if part == 0:
		_draw_skillcard_gauge(canvas, rect, _get_skillcard_texture(str(skill.get("id", ""))), fill_ratio, skill_color)
		if active:
			var active_pulse: float = 0.5 + 0.5 * sin(time_seconds * 6.7)
			canvas.draw_rect(rect, Color(1.0, 0.78, 0.22, 0.16 + 0.12 * active_pulse))
		elif used:
			canvas.draw_rect(rect, Color(0.0, 0.0, 0.0, 0.58))
		elif not ready and fill_ratio > 0.0 and fill_ratio < 1.0:
			var edge_x: float = rect.position.x + rect.size.x * fill_ratio
			canvas.draw_line(
				Vector2(edge_x, rect.position.y + 1.0),
				Vector2(edge_x, rect.end.y - 1.0),
				Color(1.0, 0.86, 0.34, 0.48),
				max(1.0, round(1.0 * scale_factor))
			)
		if flash > 0.0:
			canvas.draw_rect(
				rect.grow(2.0 * scale_factor),
				Color(skill_color.r, skill_color.g, skill_color.b, 0.20 * flash),
				true
			)
	else:
		var border_color := Color(0.24, 0.24, 0.32, 0.56)
		var border_width: float = max(1.0, round(1.0 * scale_factor))
		if active:
			var cast_pulse: float = 0.7 + 0.3 * sin(time_seconds * 5.0)
			border_color = Color(1.0, 0.84, 0.26, 0.88 * cast_pulse)
			border_width = max(1.0, round(2.0 * scale_factor))
		elif ready:
			var ready_pulse: float = 0.6 + 0.4 * sin(time_seconds * 2.9)
			border_color = Color(0.40, 0.86, 0.58, 0.70 * ready_pulse)
		elif used:
			border_color = Color(0.28, 0.25, 0.25, 0.54)
		Tray.draw_state_fill(canvas, rect, border_color, 0.14 + 0.01 * (border_width))
		var side_w: float = max(1.0, round(SIDE_STRIP_BASE * scale_factor))
		canvas.draw_rect(
			Rect2(rect.position + Vector2(0.0, border_width), Vector2(side_w, max(1.0, rect.size.y - border_width * 2.0))),
			Color(0.86, 0.20, 0.18, 0.72)
		)
		BossSkillCardHudSpec.draw_trigger_marker(canvas, skill, rect, scale_factor)


func _draw_skillcard_gauge(
	canvas: CanvasItem,
	rect: Rect2,
	skillcard: Texture2D,
	fill_ratio: float,
	fallback_color: Color
) -> void:
	var clamped_fill: float = clamp(fill_ratio, 0.0, 1.0)
	if skillcard == null:
		canvas.draw_rect(rect, Color(fallback_color.r * 0.16, fallback_color.g * 0.13, fallback_color.b * 0.10, 1.0))
		if clamped_fill > 0.0:
			canvas.draw_rect(
				Rect2(rect.position, Vector2(rect.size.x * clamped_fill, rect.size.y)),
				Color(fallback_color.r * 0.55, fallback_color.g * 0.28, fallback_color.b * 0.18, 1.0)
			)
		return
	# 종횡비 보존(cover) 게이지 draw는 공용 스펙으로 단일화(찌그러짐 방지).
	BossSkillCardHudSpec.draw_skillcard_gauge_fill(
		canvas,
		rect,
		skillcard,
		Rect2(Vector2.ZERO, skillcard.get_size()),
		clamped_fill,
		Color(0.18, 0.16, 0.18, 1.0),
		Color(1.0, 1.0, 1.0, 1.0)
	)


func _skill_entries(skills: Array) -> Array:
	var entries := []
	for value in skills:
		if value is Dictionary:
			entries.append(value)
	return entries


func _sort_entries(a: Dictionary, b: Dictionary) -> bool:
	return BossSkillCardHudSpec.compare_skill_entries_by_next_activation(a, b)


func _prune_queue_positions(entries: Array) -> void:
	for id in hud_obstacle_rects.keys():
		if not entries.any(func(entry: Dictionary) -> bool: return str(entry.get("id", "")) == id):
			hud_obstacle_rects.erase(id)
	BossSkillCardHudSpec.prune_card_stores(_queue_positions, _card_fills, entries)


func _get_skillcard_texture(skill_id: String) -> Texture2D:
	if skill_id == "fan_throw":
		if _skillcard_texture == null:
			_skillcard_texture = ProjectResourceLoader.load_texture(
				FAN_THROW_SKILLCARD_TEXTURE_PATH,
				"[Stage1GaksitalBossSkillHud] missing skillcard texture: %s",
				"[Stage1GaksitalBossSkillHud] failed to load skillcard texture: %s"
			)
		return _skillcard_texture
	if skill_id == "fan_wind" and FAN_WIND_SKILLCARD_TEXTURE_PATH != "":
		if _fan_wind_skillcard_texture == null:
			_fan_wind_skillcard_texture = ProjectResourceLoader.load_texture(
				FAN_WIND_SKILLCARD_TEXTURE_PATH,
				"[Stage1GaksitalBossSkillHud] missing fan wind skillcard texture: %s",
				"[Stage1GaksitalBossSkillHud] failed to load fan wind skillcard texture: %s"
			)
		return _fan_wind_skillcard_texture
	return null


func _get_tooltip_info(skill: Dictionary) -> Dictionary:
	var skill_id: String = str(skill.get("id", ""))
	if skill_id == "fan_throw":
		return {
			"name": "부채던지기",
			"trigger": "즉시 발동",
			"cooldown_seconds": 16.0,
			"description": "회전하는 부채를 던집니다. 맞으면 잠시 기절하고 밀려납니다.",
		}
	if skill_id == "fan_wind":
		return {
			"name": "부채바람",
			"trigger": "보스 타격 시 발동",
			"cooldown_seconds": 20.0,
			"description": "부채바람 소용돌이로 공을 붙잡았다가 아래로 방출합니다.",
		}
	if LingpetRailCard.is_lingpet_skill(skill) or skill_id == LingpetRailCard.SKILL_ID:
		return LingpetRailCard.tooltip_info(skill)
	return {}
