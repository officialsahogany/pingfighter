extends RefCounted

# Presentation only. Boot owns assets; prepare/update own shaping and counters.
# Draw and hit testing share the exact layout. No run state or RNG lives here.
const PANEL := Rect2(12, 22, 736, 706)
const INNER_CONTENT_RECT := Rect2(20, 30, 720, 690)
const PANEL_FIELD_SIZE := Vector2(760, 750) # 저작 기준 전장. 전투 폭(1334)에선 어둡기 덮개만 전 폭, 패널은 중앙 정렬.
const INK := Color("37241c")
const MUTED := Color("75583e")
const GOLD := Color("b58a43")
const RED := Color("7c3026")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const PerkIcons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const ItemIcons := preload("res://scripts/hud/active_item_hud_visuals.gd")
const ItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const PillarUi := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Muhon := preload("res://scripts/effects/common_starpoint_visual_host.gd")
const Buttons := preload("res://scripts/ui/hwangyeok_unified_button_drawer.gd")
const SkillPaths := preload("res://scripts/resources/battle_skill_icon_paths.gd")
const Normalizer := preload("res://scripts/resources/skill_orb_texture_normalizer.gd")
const Quality := preload("res://scripts/core/battle_render_quality.gd")
const Loc := preload("res://scripts/tower_ascent/tower_ascent_settlement_localization.gd")
const Bosses := preload("res://scripts/tower_ascent/tower_ascent_boss_registry.gd")
const MapIcons := preload("res://scripts/tower_ascent/tower_ascent_map_iconography.gd")
const HEADER_LANDSCAPE_SOURCE := Rect2(48, 40, 1756, 330)
const RECORD_LANDSCAPE_SOURCE := Rect2(48, 66, 510, 294)
const LANDSCAPE_TINT := Color(1.0, 0.97, 0.90) # Warm ink matches the underlying hanji.
const SHOW_RUN_RECORD_SUB := true # Optional all-time context: one rendering branch.
const RECORD_VALUE_SIZE := 26
const RECORD_VALUE_HEIGHT := 37.0 # Measured 26px CJK shaped height (Latin: 36px).
const RECORD_SUB_Y := 27.0 + RECORD_VALUE_HEIGHT
const RECORD_ICONS_Y := RECORD_SUB_Y + 20.0
const RECORD_CELL_HEIGHT := RECORD_ICONS_Y + 82.0 + 4.0
const TOOLTIP_FADE := 12.0
const TOOLTIP_PAPER := Color("f7ead0")
const CELL_SHIFT_Y := 8.0
const ART := {
	"paper": "res://assets/ui/runtime_perk/runtime_perk_hanji_card_surface_imagegen_v2.png",
	"landscape": "res://assets/ui/feedback23_d/d2_panel_imagegen_c01.png",
	"socket": "res://assets/ui/feedback23_d/d2_socket_imagegen_c01.png",
}
static var _assets: Dictionary = {}
static var _perks := PerkIcons.new()
static var _items := ItemIcons.new()
static var _item_catalog := ItemCatalog.new()
static var _buttons := Buttons.new()
static var _boss_registry := Bosses.new()
static var _boot_jobs: Array = []
static var _boot_index := 0
static var _boot_done := false
static var _texture_load_count := 0
static var _tooltip_plate: StyleBoxTexture
var _pillar := PillarUi.new()
var _model: Dictionary = {}
var _source_model: Dictionary = {}
var _layout: Dictionary = {}
var _texts: Dictionary = {}
var _numbers: Dictionary = {}
var _font: Font
var _elapsed := 0.0
var _pointer := Vector2(-1, -1)
var _pressed := false
var _touch_pointer := false
var _record_touch_active := false
var _static_hud_lod := false
var _last_draw_receipt: Dictionary = {}
var _guardian_icons: WeakRef
var _field_width: float = PANEL_FIELD_SIZE.x


func set_guardian_icon_renderer(renderer: Object) -> void:
	_guardian_icons = weakref(renderer) if is_instance_valid(renderer) else null


func prewarm_step() -> bool:
	if _boot_done:
		return true
	if _boot_jobs.is_empty():
		for key: String in ART:
			_boot_jobs.append({"kind": "art", "id": key, "path": ART[key]})
		_boot_jobs.append({"kind": "fragments"})
		_boot_jobs.append({"kind": "buttons"})
		for floor_number in range(Bosses.PLAYABLE_ROSTER_FLOOR_MIN, Bosses.PLAYABLE_ROSTER_FLOOR_MAX + 1):
			for slot: Dictionary in _boss_registry.get_floor_slots(floor_number):
				var id := _boss_registry.resolve_boss_icon_id_for_node({"boss_slot_id": slot.slot_id})
				_boot_jobs.append({"kind": "boss", "id": id, "path": MapIcons.BOSS_ICON_PATH_FORMAT % id})
		for id: String in ItemCatalog.CATALOG_ORDER:
			_boot_jobs.append({"kind": "item", "id": id})
		for id: String in _perks.covered_ids():
			_boot_jobs.append({"kind": "perk", "id": id})
		var maps := {"smasher": SkillPaths.SMASHER_SKILL_ICON_PATHS,
			"viper": SkillPaths.VIPER_SKILL_ICON_PATHS, "soldier": SkillPaths.COMMANDO_SKILL_ICON_PATHS}
		for character: String in maps:
			for id: String in maps[character]:
				_boot_jobs.append({"kind": "skill", "id": id, "character": character, "path": maps[character][id]})
	var job: Dictionary = _boot_jobs[_boot_index]
	match str(job.kind):
		"art":
			_assets[job.id] = _load_texture(job.path)
		"boss":
			_assets["boss:" + str(job.id)] = _load_texture(job.path)
		"fragments":
			_bake_fragments()
		"buttons":
			_buttons.prewarm_assets()
		"item":
			var data := _item_catalog.build_item_by_name(job.id)
			if not data.is_empty():
				var texture := _items.get_icon_texture(data)
				if texture != null:
					texture.get_rid()
		"perk":
			_perks.prewarm_settlement_icon(job.id)
		"skill":
			var texture := _load_texture(job.path)
			if texture != null:
				_assets[job.character + ":" + job.id] = Normalizer.normalize(job.id, texture)
	_boot_index += 1
	_boot_done = _boot_index >= _boot_jobs.size()
	return _boot_done


static func _load_texture(path: String) -> Texture2D:
	_texture_load_count += 1
	var texture := Loader.load_imported_texture(path,
		"Settlement texture missing at %s", "Settlement texture failed at %s")
	if texture != null:
		texture.get_rid()
	return texture


static func _bake_fragments() -> void:
	# Deterministic tiny boot bakes; never Image work in draw/update/open.
	for kind: String in ["brush", "fret", "cross"]:
		var size := Vector2i(256, 32) if kind == "brush" else Vector2i(52, 52)
		var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
		for y in range(size.y):
			for x in range(size.x):
				var color := Color.TRANSPARENT
				if kind == "brush":
					var edge := 3 + int(sin(x * 0.027) * 1.5 + sin(x * 0.097))
					var bottom := 29 - int(sin(x * 0.039) * 1.5)
					if y >= edge and y < bottom and x > y / 3 and x < 254 - y / 2:
						var edge_alpha := 0.52 if y == edge or y == bottom - 1 else 0.92
						color = Color(RED, edge_alpha)
				elif kind == "fret":
					if (x < 4 and y < 44) or (y < 4 and x < 44) or (x >= 12 and x < 16 and y < 28) or (y >= 24 and y < 28 and x < 28) or (y >= 12 and y < 16 and x >= 12 and x < 28) or (x >= 24 and x < 28 and y >= 12 and y < 28):
						color = GOLD
				else:
					if x > 7 and x < 45 and (absi(x - y) < 3 or absi(51 - x - y) < 3):
						color = Color("806343")
				image.set_pixel(x, y, color)
		_assets[kind] = ImageTexture.create_from_image(image)
		if kind == "fret":
			image.flip_x()
			_assets["fret_tr"] = ImageTexture.create_from_image(image)
			image.flip_y()
			_assets["fret_br"] = ImageTexture.create_from_image(image)
			image.flip_x()
			_assets["fret_bl"] = ImageTexture.create_from_image(image)
	_bake_header_wash()
	_bake_strike_seal()
	_bake_record_tooltip()


static func _bake_record_tooltip() -> void:
	# Twelve-pixel edge fade, no shadow or enclosing border; lower gold line only.
	var image := Image.create(256, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(256):
			var horizontal := smoothstep(0.0, TOOLTIP_FADE, minf(x, 255 - x))
			var vertical := smoothstep(0.0, TOOLTIP_FADE, minf(y, 63 - y))
			var fade := horizontal * vertical
			var color := Color(TOOLTIP_PAPER, fade * 0.90)
			if y == 52:
				color = Color(GOLD, fade * 0.65)
			image.set_pixel(x, y, color)
	_assets["record_tooltip"] = ImageTexture.create_from_image(image)
	_tooltip_plate = StyleBoxTexture.new()
	_tooltip_plate.texture = _assets.record_tooltip
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		_tooltip_plate.set_texture_margin(side, TOOLTIP_FADE)


static func _bake_header_wash() -> void:
	# Hanji wash fades on all edges; no flat plate behind the title or subtitle.
	var image := Image.create(256, 40, false, Image.FORMAT_RGBA8)
	for y in range(40):
		for x in range(256):
			var horizontal := smoothstep(0.0, 0.23, minf(x / 255.0, 1.0 - x / 255.0))
			var vertical := smoothstep(0.0, 0.22, minf(y / 39.0, 1.0 - y / 39.0))
			image.set_pixel(x, y, Color(Color("f3e4c5"), horizontal * vertical * 0.62))
	_assets["header_wash"] = ImageTexture.create_from_image(image)


static func _strike_coverage(point: Vector2, rising: bool) -> float:
	var start := Vector2(12, 11) if not rising else Vector2(40, 11)
	var finish := Vector2(41, 41) if not rising else Vector2(11, 40)
	var tangent := (finish - start).normalized()
	var relative := point - start
	var along := relative.dot(tangent)
	var length := start.distance_to(finish)
	if along < 0.0 or along > length:
		return 0.0
	var side := relative.dot(Vector2(-tangent.y, tangent.x))
	var t := along / length
	var half_width := 3.0 + sin(t * PI) * 0.9
	var coverage := clampf(half_width + 0.5 - absf(side), 0.0, 1.0)
	coverage *= smoothstep(0.0, 1.3, along) * smoothstep(0.0, 1.8, length - along)
	# Broken bristles split the dry ends; deterministic texture, no gameplay RNG.
	if t > 0.72 or t < 0.13:
		var grain := sin(side * 3.2 + along * 0.32 + (1.1 if rising else 0.0))
		coverage *= lerpf(0.15, 1.0, smoothstep(-0.4, 0.4, grain))
	return coverage


static func _bake_strike_seal() -> void:
	var image := Image.create(52, 52, false, Image.FORMAT_RGBA8)
	for y in range(52):
		for x in range(52):
			var point := Vector2(x + 0.5, y + 0.5)
			var radius := point.distance_to(Vector2(26, 26))
			var fill := clampf(22.0 - radius, 0.0, 1.0) * 0.10
			var rim := clampf(1.0 - absf(radius - 21.0), 0.0, 1.0) * 0.22
			var color := Color(RED, maxf(fill, rim))
			var shadow_point := point - Vector2(0, 1)
			var shadow := maxf(_strike_coverage(shadow_point, false), _strike_coverage(shadow_point, true))
			color = color.blend(Color(GOLD, shadow * 0.72))
			var ink := maxf(_strike_coverage(point, false), _strike_coverage(point, true))
			image.set_pixel(x, y, color.blend(Color(INK, ink * 0.90)))
	_assets["strike_seal"] = ImageTexture.create_from_image(image)


static func build_layout(panel_rect: Rect2, model: Dictionary) -> Dictionary:
	# Authored at 760x750. All children, text, badges and the hit rect derive here.
	var boxes := {
		"header": Rect2(8, 8, 720, 138), "title": Rect2(106, 27, 524, 50),
		"floor_text": Rect2(566, 32, 140, 38), "body": Rect2(30, 84, 676, 48),
		"title_wash": Rect2(156, 24, 424, 58), "body_wash": Rect2(106, 82, 524, 54),
		"divider": Rect2(40, 145, 656, 1), "summary_brush": Rect2(26, 158, 230, 26),
		"summary_title": Rect2(38, 158, 206, 26),
		"gold_gained": Rect2(26, 192, 196, 92), "muhon_gained": Rect2(234, 192, 196, 92),
		"mugong": Rect2(442, 192, 268, 92), "ball_hits": Rect2(26, 296, 232, 98),
		"item_uses": Rect2(270, 296, 440, 98), "run_record": Rect2(26, 406, 336, RECORD_CELL_HEIGHT),
		"chosik_uses": Rect2(374, 406, 336, RECORD_CELL_HEIGHT),
		"closing_line": Rect2(100, 584, 536, 46), "confirm": Rect2(280, 642, 176, 50),
		"closing_left": Rect2(30, 604, 54, 1), "closing_right": Rect2(652, 604, 54, 1),
	}
	for key: String in ["gold_gained", "muhon_gained", "ball_hits"]:
		var cell: Rect2 = boxes[key]
		boxes[key + "_icon"] = Rect2(cell.position + Vector2(14, (cell.size.y - 52) / 2), Vector2(52, 52))
		boxes[key + "_label"] = Rect2(cell.position + Vector2(78, 12), Vector2(cell.size.x - 88, 24))
		boxes[key + "_value"] = Rect2(cell.position + Vector2(76, 34), Vector2(cell.size.x - 86, 54))
	for key: String in ["mugong", "item_uses", "run_record", "chosik_uses"]:
		var cell: Rect2 = boxes[key]
		boxes[key + "_label"] = Rect2(cell.position + Vector2(12, 7), Vector2(cell.size.x - 24, 20))
		# Symmetric label clearance keeps the empty copy at the actual cell center.
		boxes[key + "_empty"] = Rect2(cell.position + Vector2(14, 29), cell.size - Vector2(28, 58))
		boxes[key + "_badge"] = Rect2(cell.end - Vector2(48, cell.size.y - 6), Vector2(36, 20))
	var record_cell: Rect2 = boxes.run_record
	boxes["run_record_value"] = Rect2(record_cell.position + Vector2(12, 27), Vector2(248, RECORD_VALUE_HEIGHT))
	boxes["run_record_sub"] = Rect2(record_cell.position + Vector2(12, RECORD_SUB_Y), Vector2(312, 18))
	boxes["run_record_seal"] = Rect2(record_cell.position + Vector2(9, RECORD_SUB_Y), Vector2(110, 18))
	boxes["run_record_badge"] = Rect2(record_cell.position + Vector2(280, 6), Vector2(44, 20))
	boxes["run_record_label"].size.x = 258
	boxes["run_record_landscape"] = Rect2(record_cell.position + Vector2(6, 4), Vector2(246, 66))
	if bool(model.get("undefeated_medal", false)):
		var label := Loc.text("tower_ascent.settlement.medal_badge")
		var width := minf(174, ThemeDB.fallback_font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 20)
		boxes["medal_badge"] = Rect2(record_cell.position + Vector2(324 - width, 27 + (RECORD_VALUE_HEIGHT - 22) * 0.5), Vector2(width, 22))
		boxes["medal_text"] = Rect2(boxes.medal_badge.position + Vector2(10, 2), Vector2(width - 20, 18))
		boxes["run_record_value"].size.x = minf(248, 304 - width)
	var icon_count := mini(14, model.get("run_record", {}).get("defeated", []).size())
	# Two rows leave only 4px: do not squeeze a 12px discovery line into that gap.
	var discovery := icon_count <= 7 and not str(model.get("codex_discovery_line", "")).is_empty()
	var icon_area := Rect2(record_cell.position + Vector2(12, RECORD_ICONS_Y), Vector2(312, 82 - (22 if discovery else 0)))
	boxes["run_record_icon_area"] = icon_area
	var icon_y := icon_area.position.y if icon_count > 7 else icon_area.get_center().y - 19
	for index in range(icon_count):
		boxes["run_record_icon_%d" % index] = Rect2(Vector2(record_cell.position.x + 12 + (index % 7) * 44, icon_y + floori(index / 7.0) * 44), Vector2(38, 38))
	if discovery:
		boxes["codex_discovery_line"] = Rect2(record_cell.position + Vector2(12, RECORD_CELL_HEIGHT - 22), Vector2(312, 18))
	for index in range(mini(4, model.get("mugong", []).size())):
		boxes["mugong_%d" % index] = Rect2(454 + index * 63, 222, 56, 56)
	for index in range(mini(4, model.get("item_uses", []).size())):
		var x := 280 + index * 105
		boxes["item_%d_icon" % index] = Rect2(x + 29, 322, 44, 44)
		boxes["item_%d_name" % index] = Rect2(x, 366, 102, 14)
		boxes["item_%d_count" % index] = Rect2(x, 379, 102, 14)
	for index in range(mini(8, model.get("chosik_uses", []).size())):
		var x := 386 + (index % 2) * 156
		var y := 434 + floori(index / 2.0) * 30
		boxes["chosik_%d_icon" % index] = Rect2(x, y, 30, 30)
		boxes["chosik_%d_name" % index] = Rect2(x + 34, y, 73, 30)
		boxes["chosik_%d_count" % index] = Rect2(x + 109, y, 43, 30)
	# All cell children have been derived; move the grid once, including hit rects.
	for key: String in boxes:
		if boxes[key].position.y >= 192 and boxes[key].position.y < 584:
			boxes[key].position.y += CELL_SHIFT_Y
	var guardian: Dictionary = model.get("guardian", {})
	if not guardian.is_empty():
		var font := ThemeDB.fallback_font
		var title_width := font.get_string_size(str(guardian.title_text), HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		var sealed_width := font.get_string_size(str(guardian.sealed_text), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var with_width := font.get_string_size(str(guardian.with_text), HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var text_width := minf(354, maxf(with_width, title_width + (sealed_width + 6 if sealed_width > 0 else 0)))
		var left := 710 - text_width
		boxes["guardian_tag"] = Rect2(left - 56, 150, text_width + 56, 44)
		boxes["guardian_portrait"] = Rect2(left - 56, 150, 44, 44)
		boxes["guardian_with"] = Rect2(left, 150, text_width, 19)
		boxes["guardian_title"] = Rect2(left, 169, text_width - (sealed_width + 6 if sealed_width > 0 else 0), 25)
		boxes["guardian_sealed"] = Rect2(710 - sealed_width, 172, sealed_width, 20)
	var scale := panel_rect.size / PANEL.size
	for key: String in boxes:
		var rect: Rect2 = boxes[key]
		boxes[key] = Rect2(panel_rect.position + rect.position * scale, rect.size * scale)
	boxes["panel"] = panel_rect
	boxes["inner"] = Rect2(panel_rect.position + (INNER_CONTENT_RECT.position - PANEL.position) * scale, INNER_CONTENT_RECT.size * scale)
	var corner_area: Rect2 = boxes.inner.grow(-3)
	var corner_size := Vector2(20, 20) * scale
	boxes["fret"] = Rect2(corner_area.position, corner_size)
	boxes["fret_tr"] = Rect2(Vector2(corner_area.end.x - corner_size.x, corner_area.position.y), corner_size)
	boxes["fret_br"] = Rect2(corner_area.end - corner_size, corner_size)
	boxes["fret_bl"] = Rect2(Vector2(corner_area.position.x, corner_area.end.y - corner_size.y), corner_size)
	boxes["confirm_hit"] = boxes.confirm
	return boxes


func prepare(model: Dictionary, restart: bool = true, panel_rect: Rect2 = PANEL) -> void:
	# PW-11(실플레이 10차, 2026-09-16): 등정 종료는 전투 폭을 유지한다. model.field_width(호출자가
	# PlayfieldWidthPolicy.get_width(owner) 를 싣는다)가 760 보다 넓으면 760 저작 패널·레이아웃·히트 rect 를
	# (폭-760)/2 만큼 x 로 옮긴다. 명시 panel_rect 를 준 호출자(760 픽스처 QA)는 그대로.
	var field_width := maxf(PANEL_FIELD_SIZE.x, float(model.get("field_width", PANEL_FIELD_SIZE.x)))
	if panel_rect == PANEL:
		panel_rect = Rect2(PANEL.position + Vector2(WidthPolicy.get_legacy_panel_offset_x(field_width), 0.0), PANEL.size)
	if not restart and _source_model == model and _layout.get("panel", Rect2()) == panel_rect:
		return
	_field_width = field_width
	_source_model = model.duplicate(true)
	_model = model.duplicate(true)
	# Only cached, drawable icons receive layout/hits; never leave an empty socket.
	var record: Dictionary = _model.get("run_record", {})
	record["defeated"] = record.get("defeated", []).filter(func(entry: Dictionary) -> bool: return _assets.get("boss:" + str(entry.get("icon_id", ""))) is Texture2D)
	_model["run_record"] = record
	_layout = build_layout(panel_rect, _model)
	_font = ThemeDB.fallback_font
	_texts.clear()
	_numbers.clear()
	if restart:
		_elapsed = 0.0
		_pressed = false
		_pointer = Vector2(-1, -1)
		_touch_pointer = false
		_record_touch_active = false
	for key: String in ["title", "floor_text", "body", "summary_title", "closing_line"]:
		var size := 36 if key == "title" else (26 if key == "floor_text" else (20 if key == "summary_title" else 16))
		if key == "closing_line":
			size = 15
		_cache_text(key, str(model.get(key, "")), _layout[key], size, key in ["body", "closing_line"])
	_cache_text("confirm_label", str(model.get("confirm_label", "")), _layout.confirm.grow(-12), 18)
	for key: String in ["gold_gained", "muhon_gained", "ball_hits"]:
		_cache_text(key + "_label", str(model.get(key + "_label", "")), _layout[key + "_label"], 14)
	for key: String in ["mugong", "item_uses", "run_record", "chosik_uses"]:
		var label_key := "mugong_gained_label" if key == "mugong" else ("items_used_label" if key == "item_uses" else key + "_label")
		var label_rect: Rect2 = _layout[key + "_label"]
		label_rect.size.x -= 38
		_cache_text(key + "_label", str(model.get(label_key, "")), label_rect, 14)
		var empty_key := {"mugong": "empty_mugong_text", "item_uses": "empty_items_text", "run_record": "empty_record_text", "chosik_uses": "empty_chosik_text"}
		_cache_text(key + "_empty", str(model.get(empty_key[key], "")), _layout[key + "_empty"], 15, true, HORIZONTAL_ALIGNMENT_CENTER)
		if key in ["item_uses", "chosik_uses"]:
			var overflow := maxi(0, model.get(key, []).size() - (4 if key == "item_uses" else 8))
			_cache_text(key + "_badge", "+%d" % overflow if overflow > 0 else "", _layout[key + "_badge"], 13)
	_cache_text("run_record_value", str(record.get("text", "")), _layout.run_record_value, RECORD_VALUE_SIZE)
	_cache_text("run_record_sub", str(model.get("new_record_text", "")) if record.get("new_best", false) else str(record.get("all_time_text", "")), _layout.run_record_sub, 12)
	var overflow := maxi(0, record.defeated.size() - 14)
	_cache_text("run_record_badge", "+%d" % overflow if overflow > 0 else "", _layout.run_record_badge, 13)
	for index in range(mini(14, record.defeated.size())):
		var tip := str(record.defeated[index].get("tooltip", ""))
		var size := _font.get_string_size(tip, HORIZONTAL_ALIGNMENT_LEFT, -1, 14)
		var rect := Rect2(16, 12, minf(size.x + 2, panel_rect.size.x - 64), maxf(size.y, _font.get_height(14)))
		_cache_text("run_record_tooltip_%d" % index, tip, rect, 14)
	if _layout.has("codex_discovery_line"):
		_cache_text("codex_discovery_line", str(model.get("codex_discovery_line", "")), _layout.codex_discovery_line, 12)
	if _layout.has("medal_text"):
		_cache_text("medal_text", Loc.text("tower_ascent.settlement.medal_badge"), _layout.medal_text, 12)
	if _layout.has("guardian_tag"):
		var guardian: Dictionary = model.guardian
		_cache_text("guardian_with", str(guardian.with_text), _layout.guardian_with, 12)
		_cache_text("guardian_title", str(guardian.title_text), _layout.guardian_title, 15)
		_cache_text("guardian_sealed", str(guardian.sealed_text), _layout.guardian_sealed, 12)
		var line_height := maxf(_font.get_height(14), _font.get_multiline_string_size("수호령", HORIZONTAL_ALIGNMENT_LEFT, -1, 14).y)
		var width := 0.0
		for line: String in guardian.tooltip_lines:
			width = maxf(width, _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x)
		width = minf(width + 2, panel_rect.size.x - 64)
		for index in range(mini(3, guardian.tooltip_lines.size())):
			_cache_text("guardian_tooltip_%d" % index, guardian.tooltip_lines[index], Rect2(16, 12 + index * line_height, width, line_height), 14)
	for index in range(mini(4, model.get("item_uses", []).size())):
		var entry: Dictionary = model.item_uses[index]
		_cache_text("item_%d_name" % index, str(entry.name), _layout["item_%d_name" % index], 12)
		_cache_text("item_%d_count" % index, _count_times(int(entry.count)), _layout["item_%d_count" % index], 13)
	for index in range(mini(8, model.get("chosik_uses", []).size())):
		var entry: Dictionary = model.chosik_uses[index]
		_cache_text("chosik_%d_name" % index, str(entry.name), _layout["chosik_%d_name" % index], 14)
		_cache_text("chosik_%d_count" % index, _count_times(int(entry.count)), _layout["chosik_%d_count" % index], 14)
	if model.get("mugong", []).size() > 4:
		_cache_text("mugong_badge", "+%d" % (model.mugong.size() - 3), _layout.mugong_3, 18)
	_update_numbers()


func set_static_hud_lod(enabled: bool) -> void:
	_static_hud_lod = enabled
	_update_numbers()


func update(delta: float) -> void:
	_elapsed = minf(1.2, _elapsed + maxf(0, delta))
	_update_numbers()


func handle_pointer(event: InputEvent) -> bool:
	# Godot synthesizes mouse events with device -1 after touch. Do not turn a
	# record touch into a confirmation or leave a mouse hover after release.
	if event is InputEventMouse and event.device == -1 and _touch_pointer:
		return true
	if event is InputEventMouse:
		_pointer = event.position
		_touch_pointer = false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_pressed = event.pressed
	elif event is InputEventScreenTouch:
		_pointer = event.position
		_pressed = event.pressed
		_touch_pointer = true
		var consumed := _record_touch_active
		if event.pressed:
			_record_touch_active = _record_icon_at_pointer() >= 0 or _guardian_at_pointer()
			consumed = _record_touch_active
		else:
			_record_touch_active = false
		return consumed
	elif event is InputEventScreenDrag and _touch_pointer and _pressed:
		_pointer = event.position
		return _record_touch_active
	return false


func _record_icon_at_pointer() -> int:
	if _layout.is_empty():
		return -1
	for index in range(mini(14, _model.get("run_record", {}).get("defeated", []).size())):
		if _layout["run_record_icon_%d" % index].has_point(_pointer):
			return index
	return -1


func _guardian_at_pointer() -> bool:
	return _layout.has("guardian_tag") and _layout.guardian_tag.has_point(_pointer)


func is_confirm_hovered() -> bool:
	return not _layout.is_empty() and _layout.confirm_hit.has_point(_pointer)


func _reduced() -> bool:
	return _static_hud_lod or Quality.is_fps_cap_lod_active() or Quality.is_high_refresh_lod_active()


func _update_numbers() -> void:
	if _model.is_empty():
		return
	var t := 1.0 if _reduced() else clampf(_elapsed / 0.6, 0, 1)
	var eased := 1.0 - pow(1.0 - t, 3.0)
	for key: String in ["gold_gained", "muhon_gained", "ball_hits"]:
		var value := int(round(float(_model.get(key, 0)) * eased))
		if _numbers.get(key, -1) == value:
			continue
		_numbers[key] = value
		var formatted := _count_times(value) if key == "ball_hits" else _pillar.format_gold_amount(value)
		_cache_text(key + "_value", formatted, _layout[key + "_value"], 36)


func _count_times(value: int) -> String:
	return Loc.text("tower_ascent.settlement.count_times", {"count": _pillar.format_gold_amount(value)})


func _cache_text(key: String, value: String, rect: Rect2, size: int, wrap: bool = false, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var fitted := size
	var text := value
	if wrap:
		text = _wrap(value, rect.size.x, size)
		while fitted > 11 and _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).y > rect.size.y:
			fitted -= 1
			text = _wrap(value, rect.size.x, fitted)
	else:
		while fitted > 11 and _font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > rect.size.x:
			fitted -= 1
	# Fallback CJK fonts can have taller shaped metrics than the primary font.
	# Measure the actual text, including single-line labels and counters.
	while fitted > 8 and _font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).y > rect.size.y:
		fitted -= 1
		if wrap:
			text = _wrap(value, rect.size.x, fitted)
	var lines := text.split("\n")
	var line_height := _font.get_height(fitted)
	var max_lines := maxi(1, int(rect.size.y / line_height))
	if lines.size() > max_lines:
		lines.resize(max_lines)
		lines[max_lines - 1] += ".."
	for index in range(lines.size()):
		var line: String = lines[index]
		if _font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > rect.size.x:
			while not line.is_empty() and _font.get_string_size(line + "..", HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).x > rect.size.x:
				line = line.left(-1)
			lines[index] = line + ".."
	var final_text := "\n".join(lines)
	_texts[key] = {"text": final_text, "rect": rect, "size": fitted,
		"height": _font.get_multiline_string_size(final_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fitted).y,
		"ascent": _font.get_ascent(fitted), "alignment": alignment}


func _wrap(value: String, width: float, size: int) -> String:
	var lines := PackedStringArray()
	for paragraph: String in value.split("\n"):
		var line := ""
		for character: String in paragraph:
			if not line.is_empty() and _font.get_string_size(line + character, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x > width:
				lines.append(line.strip_edges())
				line = ""
			line += character
		lines.append(line.strip_edges())
	return "\n".join(lines)


func draw(canvas: CanvasItem) -> void:
	if _layout.is_empty():
		return
	var reduced := _reduced()
	var alpha := 1.0 if reduced else clampf(_elapsed / 0.25, 0, 1)
	# 어둡게 덮는 사각형은 전투 전 폭(전투 폭 유지, PW-11); 패널은 _layout 이 이미 중앙 정렬돼 있다.
	canvas.draw_rect(Rect2(0, 0, _field_width, PANEL_FIELD_SIZE.y), Color(0.018, 0.012, 0.01, 0.9))
	var paper: Texture2D = _assets.get("paper")
	if paper != null:
		canvas.draw_texture_rect_region(paper, _layout.panel, Rect2(64, 338, 896, 860), Color(1, 1, 1, alpha))
	canvas.draw_rect(_layout.panel, Color(GOLD, alpha), false, 3)
	canvas.draw_rect(_layout.panel.grow(-4), Color(RED, alpha * 0.65), false, 1)
	canvas.draw_rect(_layout.inner, Color(GOLD, alpha), false, 1.5)
	for corner: String in ["fret", "fret_tr", "fret_br", "fret_bl"]:
		_texture(canvas, corner, _layout[corner], alpha)
	_draw_landscape(canvas, _layout.header, HEADER_LANDSCAPE_SOURCE, 0.62 * alpha, false, 0.70)
	_texture(canvas, "header_wash", _layout.title_wash, alpha)
	_texture(canvas, "header_wash", _layout.body_wash, alpha)
	canvas.draw_rect(_layout.divider, Color(GOLD, alpha))
	_texture(canvas, "brush", _layout.summary_brush, alpha)
	_text(canvas, "summary_title", Color("f5e7c8"), alpha)
	var title_alpha := alpha if reduced else clampf((_elapsed - 0.15) / 0.25, 0, 1)
	_text(canvas, "title", INK, title_alpha, HORIZONTAL_ALIGNMENT_CENTER)
	_text(canvas, "floor_text", RED, title_alpha, HORIZONTAL_ALIGNMENT_RIGHT)
	_text(canvas, "body", MUTED, alpha, HORIZONTAL_ALIGNMENT_CENTER)
	for key: String in ["gold_gained", "muhon_gained", "mugong", "ball_hits", "item_uses", "run_record", "chosik_uses"]:
		_cell(canvas, _layout[key], alpha)
		_text(canvas, key + "_label", MUTED, alpha)
	for key: String in ["gold_gained", "muhon_gained", "ball_hits"]:
		var rect: Rect2 = _layout[key + "_icon"]
		if key == "gold_gained":
			_pillar.draw_gold_coin_icon(canvas, rect.get_center(), rect.size.x, 1.0, alpha)
		elif key == "muhon_gained":
			Muhon.draw_muhon_fallback(canvas, rect.get_center(), rect.size.x * 0.43, alpha, 0.0)
		else:
			_texture(canvas, "strike_seal", rect, alpha)
		_text(canvas, key + "_value", INK, alpha)
	_draw_mugong(canvas, alpha, reduced)
	_draw_usage(canvas, alpha)
	_draw_landscape(canvas, _layout.run_record_landscape, RECORD_LANDSCAPE_SOURCE, 0.32 * alpha, true, 0.52)
	_text(canvas, "run_record_value", INK, alpha)
	if SHOW_RUN_RECORD_SUB:
		if _model.run_record.get("new_best", false):
			_texture(canvas, "brush", _layout.run_record_seal, alpha * 0.18)
		_text(canvas, "run_record_sub", RED if _model.run_record.get("new_best", false) else MUTED, alpha)
	_text(canvas, "run_record_badge", RED, alpha, HORIZONTAL_ALIGNMENT_RIGHT)
	var hovered := _draw_run_record_icons(canvas, alpha)
	var guardian_receipt := _draw_guardian(canvas, alpha)
	_text(canvas, "codex_discovery_line", MUTED, alpha)
	if _layout.has("medal_badge"):
		_texture(canvas, "brush", _layout.medal_badge, alpha * 0.18)
	_text(canvas, "medal_text", RED, alpha)
	canvas.draw_rect(_layout.closing_left, Color(GOLD, alpha))
	canvas.draw_rect(_layout.closing_right, Color(GOLD, alpha))
	_text(canvas, "closing_line", RED, alpha, HORIZONTAL_ALIGNMENT_CENTER)
	# UI-007 painted chrome is the sole button plate; no procedural halo behind it.
	var receipt: Dictionary = _buttons.draw_chrome(canvas, _layout.confirm, true, true,
		is_confirm_hovered(), _pressed and is_confirm_hovered(), reduced)
	var button_label_rect: Rect2 = receipt.get("label_rect", _layout.confirm)
	_text(canvas, "confirm_label", Color("f8e6b6"), 1.0, HORIZONTAL_ALIGNMENT_CENTER, button_label_rect.get_center() - _layout.confirm.get_center())
	var tooltip := _draw_guardian_tooltip(canvas, alpha) if _guardian_at_pointer() and (not _touch_pointer or _pressed) else _draw_record_tooltip(canvas, hovered, alpha)
	_last_draw_receipt = {"panel": _layout.panel, "inner": _layout.inner, "confirm_hit": _layout.confirm_hit,
		"field_width": _field_width, "panel_offset_x": _layout.panel.position.x - PANEL.position.x,
		"guardian": guardian_receipt, "guardian_tag_draws": 0 if guardian_receipt.is_empty() else 1,
		"button": receipt, "asset_jobs": _boot_index, "assets_ready": _boot_done, "reduced": reduced,
		"run_record_icon_count": mini(14, _model.run_record.defeated.size()), "tooltip": tooltip,
		"discovery_omitted": not str(_model.get("codex_discovery_line", "")).is_empty() and not _texts.has("codex_discovery_line"),
		"elapsed": _elapsed, "numbers": _numbers.duplicate(), "mugong_count": _model.get("mugong", []).size()}


func _cell(canvas: CanvasItem, rect: Rect2, alpha: float) -> void:
	canvas.draw_rect(rect, Color(1.0, 0.94, 0.80, 0.32 * alpha))
	canvas.draw_rect(rect, Color(GOLD, alpha), false, 1.5)
	canvas.draw_rect(rect.grow(-3), Color(RED, 0.35 * alpha), false, 1)
	_texture(canvas, "fret", Rect2(rect.position + Vector2(4, 4), Vector2(13, 13)), alpha * 0.7)
	_texture(canvas, "fret_tr", Rect2(Vector2(rect.end.x - 17, rect.position.y + 4), Vector2(13, 13)), alpha * 0.7)
	_texture(canvas, "fret_br", Rect2(rect.end - Vector2(17, 17), Vector2(13, 13)), alpha * 0.7)
	_texture(canvas, "fret_bl", Rect2(Vector2(rect.position.x + 4, rect.end.y - 17), Vector2(13, 13)), alpha * 0.7)


func _draw_mugong(canvas: CanvasItem, alpha: float, reduced: bool) -> void:
	var entries: Array = _model.get("mugong", [])
	if entries.is_empty():
		_text(canvas, "mugong_empty", MUTED, alpha, HORIZONTAL_ALIGNMENT_CENTER)
	for index in range(mini(4, entries.size())):
		var rect: Rect2 = _layout["mugong_%d" % index]
		var entry_alpha := alpha if reduced else alpha * clampf((_elapsed - 0.35 - index * 0.08) / 0.2, 0, 1)
		if index == 3 and entries.size() > 4:
			_texture(canvas, "socket", rect, entry_alpha)
			_text(canvas, "mugong_badge", INK, entry_alpha, HORIZONTAL_ALIGNMENT_CENTER)
		else:
			if not _perks.draw_icon_circular(canvas, str(entries[index].id), rect.grow(-5), entry_alpha):
				_texture(canvas, "cross", rect.grow(-8), entry_alpha * 0.6)
			_texture(canvas, "socket", rect, entry_alpha)


func _draw_usage(canvas: CanvasItem, alpha: float) -> void:
	for key: String in ["item_uses", "chosik_uses"]:
		var entries: Array = _model.get(key, [])
		if entries.is_empty():
			_text(canvas, key + "_empty", MUTED, alpha, HORIZONTAL_ALIGNMENT_CENTER)
		_text(canvas, key + "_badge", RED, alpha, HORIZONTAL_ALIGNMENT_RIGHT)
		for index in range(mini(4 if key == "item_uses" else 8, entries.size())):
			var entry: Dictionary = entries[index]
			var prefix := ("item_%d" if key == "item_uses" else "chosik_%d") % index
			var rect: Rect2 = _layout[prefix + "_icon"]
			var texture: Texture2D
			if key == "item_uses":
				texture = _items.texture_cache.get(str(entry.get("item_data", {}).get("icon_path", "")))
			else:
				texture = _assets.get(str(_model.get("character_type", "smasher")) + ":" + str(entry.id))
			if texture != null:
				canvas.draw_texture_rect(texture, rect, false, Color(1, 1, 1, alpha))
			else:
				_texture(canvas, "cross", rect, alpha * 0.6)
			_text(canvas, prefix + "_name", INK, alpha, HORIZONTAL_ALIGNMENT_CENTER if key == "item_uses" else HORIZONTAL_ALIGNMENT_LEFT)
			_text(canvas, prefix + "_count", RED, alpha, HORIZONTAL_ALIGNMENT_CENTER if key == "item_uses" else HORIZONTAL_ALIGNMENT_RIGHT)


func _texture(canvas: CanvasItem, key: String, rect: Rect2, alpha: float) -> void:
	var texture: Texture2D = _assets.get(key)
	if texture != null:
		canvas.draw_texture_rect(texture, rect, false, Color(1, 1, 1, alpha))


func _draw_guardian(canvas: CanvasItem, alpha: float) -> Dictionary:
	if not _layout.has("guardian_tag"):
		return {}
	var rect: Rect2 = _layout.guardian_portrait
	var icons: Object = _guardian_icons.get_ref() if _guardian_icons != null else null
	var portrait := false
	if is_instance_valid(icons) and icons.has_method("draw_guardian_portrait"):
		portrait = bool(icons.call("draw_guardian_portrait", canvas, str(_model.guardian.pet_id), rect.grow(-4), alpha))
	if not portrait:
		_perks._draw_guardian_enhance_placeholder_icon(canvas, rect.grow(-4), alpha, true)
	_texture(canvas, "socket", rect, alpha * 0.9)
	_text(canvas, "guardian_with", MUTED, alpha)
	_text(canvas, "guardian_title", INK, alpha)
	_text(canvas, "guardian_sealed", MUTED, alpha)
	return {"rect": _layout.guardian_tag, "portrait": portrait, "symbol": not portrait}


func _draw_guardian_tooltip(canvas: CanvasItem, alpha: float) -> Dictionary:
	var count := mini(3, _model.guardian.tooltip_lines.size())
	if count == 0:
		return {}
	var first: Dictionary = _texts.guardian_tooltip_0
	var placement := record_tooltip_placement(_pointer, Vector2(first.rect.size.x + 32, first.rect.size.y * count + 28), _layout.panel)
	_tooltip_plate.modulate_color = Color(1, 1, 1, alpha)
	canvas.draw_style_box(_tooltip_plate, placement.rect)
	for index in range(count):
		_text(canvas, "guardian_tooltip_%d" % index, INK, alpha, HORIZONTAL_ALIGNMENT_LEFT, placement.rect.position)
	placement["guardian"] = true
	placement["lines"] = count
	placement["text"] = "\n".join(_model.guardian.tooltip_lines)
	return placement


func _draw_run_record_icons(canvas: CanvasItem, alpha: float) -> int:
	var hovered := -1
	for index in range(mini(14, _model.run_record.defeated.size())):
		var rect: Rect2 = _layout["run_record_icon_%d" % index]
		var texture: Texture2D = _assets.get("boss:" + str(_model.run_record.defeated[index].icon_id))
		if texture == null:
			continue
		var hover := rect.has_point(_pointer) and (not _touch_pointer or _pressed)
		if hover:
			hovered = index
		canvas.draw_texture_rect(texture, rect.grow(-4), false, Color(1, 1, 1, alpha * (0.95 if hover else 0.80)))
		_texture(canvas, "socket", rect, alpha * 0.9)
	return hovered


static func record_tooltip_placement(pointer: Vector2, size: Vector2, panel: Rect2) -> Dictionary:
	var position := pointer + Vector2(12, -12 - size.y)
	var flip_x := position.x + size.x > panel.end.x
	var flip_y := position.y < panel.position.y
	if flip_x:
		position.x = pointer.x - 12 - size.x
	if flip_y:
		position.y = pointer.y + 12
	position = position.clamp(panel.position, panel.end - size)
	return {"rect": Rect2(position, size), "flip_x": flip_x, "flip_y": flip_y}


func _draw_record_tooltip(canvas: CanvasItem, hovered: int, alpha: float) -> Dictionary:
	if hovered < 0:
		return {}
	var key := "run_record_tooltip_%d" % hovered
	var entry: Dictionary = _texts[key]
	var placement := record_tooltip_placement(_pointer, entry.rect.size + Vector2(32, 28), _layout.panel)
	_tooltip_plate.modulate_color = Color(1, 1, 1, alpha)
	canvas.draw_style_box(_tooltip_plate, placement.rect)
	_text(canvas, key, INK, alpha, HORIZONTAL_ALIGNMENT_LEFT, placement.rect.position)
	placement["text"] = entry.text
	placement["index"] = hovered
	return placement


func _draw_landscape(canvas: CanvasItem, rect: Rect2, source: Rect2, alpha: float, fade_right: bool, plateau: float = 0.0) -> void:
	var texture: Texture2D = _assets.get("landscape")
	if texture == null:
		return
	for index in range(24):
		var offset := float(index) / 24.0
		var direction := Vector2(1, 0) if fade_right else Vector2(0, 1)
		var span := Vector2(1.0 / 24, 1) if fade_right else Vector2(1, 1.0 / 24)
		var target := Rect2(rect.position + rect.size * direction * offset, rect.size * span)
		var region := Rect2(source.position + source.size * direction * offset, source.size * span)
		var fade := 1.0 - smoothstep(plateau, 1.0, offset + 0.5 / 24.0)
		canvas.draw_texture_rect_region(texture, target, region, Color(LANDSCAPE_TINT, alpha * fade))


func _text(canvas: CanvasItem, key: String, color: Color, alpha: float, align: int = -1, offset: Vector2 = Vector2.ZERO) -> void:
	var entry: Dictionary = _texts.get(key, {})
	if entry.is_empty() or str(entry.text).is_empty():
		return
	var rect: Rect2 = entry.rect
	var alignment: int = int(entry.get("alignment", HORIZONTAL_ALIGNMENT_LEFT)) if align < 0 else align
	var baseline := rect.position + offset + Vector2(0, (rect.size.y - float(entry.height)) * 0.5 + float(entry.ascent))
	canvas.draw_multiline_string(_font, baseline, entry.text, alignment, rect.size.x, entry.size, -1, Color(color, alpha))


func get_debug_state() -> Dictionary:
	return {"model": _model.duplicate(true), "layout": _layout.duplicate(true), "texts": _texts.duplicate(true),
		"numbers": _numbers.duplicate(), "elapsed": _elapsed, "asset_jobs": _boot_index,
		"assets_ready": _boot_done, "texture_load_count": _texture_load_count, "draw": _last_draw_receipt.duplicate(true)}
