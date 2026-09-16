extends RefCounted

const Field := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Reader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const Character := preload("res://scripts/characters/player_character_runtime.gd")
const View := preload("res://scripts/core/battle_view_layout.gd")
const PillarContext := preload("res://scripts/core/battle_draw_pillar_context.gd")
const Items := preload("res://scripts/stages/stage1/stage1_active_item_hud_scene_drawer.gd")
const MonkeyIdentity := preload("res://scripts/tower_ascent/tower_monkey_combat_identity.gd")
var _character := Character.new()
var _view := View.new()
var _pillar := PillarContext.new()
var _items := Items.new()
var _key := ""
var _context: Dictionary = {}
var build_count := 0

func build(owner: Object, width: float, height: float) -> Dictionary:
	var registry: Object = Reader.get_value(owner, "gameplay_modules", null)
	var character := _character.normalize(Reader.get_value(owner, "selected_character_type", "smasher"))
	var config := _cached(registry, _character.get_skill_config_key(character))
	var slots := int(config.get_max_skill_slots()) if config != null and config.has_method("get_max_skill_slots") else 5
	var item_slots: Array = Reader.get_array(owner, "active_item_slots")
	var capacity := _items._get_active_item_slot_capacity(registry, item_slots.size())
	var view := Vector2(width, height)
	if owner != null and owner.has_method("get_viewport_rect"):
		view = owner.get_viewport_rect().size
	var stage := int(Reader.get_value(owner, "current_stage", 1))
	var stage_drawer := _cached(registry, "stage%d_pillar_scene_drawer" % stage if stage in [3, 4] else "stage1_pillar_scene_drawer")
	var hud: Object = stage_drawer.get("hud_scene_drawer") if stage_drawer != null else null
	var perk := _cached(registry, "runtime_perk_state")
	var levels: Variant = perk.get("runtime_skill_levels") if perk != null else {}
	var revision := int(perk.get_perk_fusion_revision()) if perk != null and perk.has_method("get_perk_fusion_revision") else 0
	var pet := _cached(registry, "lingpet_egg_runtime")
	var form := _active_form(registry, pet)
	var form_renderer := _cached(registry, form + "_skill_pillar_renderer") if not form.is_empty() else null
	var pet_key := ""
	if pet != null and pet.has_method("is_companion_active") and pet.is_companion_active():
		var surface: Dictionary = pet.get_rail_card_surface()
		pet_key = str(surface.get("companion_skill_id", "")) + "|" + str(surface.get("companion_skill_id_1", ""))
	var score := _cached(registry, "scoreboard_state")
	var ember: bool = score != null and score.has_method("is_ember_mode") and score.is_ember_mode()
	var sources := str(_cached(registry, "stage1_dalji_boss_skill_cooldown_state")) + str(_cached(registry, "stage1_dalji_boss_skill_hud_renderer"))
	sources += str(_cached(registry, "stage1_gaksital_boss_skill_cooldown_state")) + str(_cached(registry, "stage1_gaksital_boss_skill_hud_renderer"))
	sources += str(_cached(registry, "stage1_pododaejang_boss_skill_cooldown_state")) + str(_cached(registry, "stage1_pododaejang_boss_skill_hud_renderer"))
	sources += str(_cached(registry, "tower_sanjeok_combat_state")) + str(_cached(registry, "tower_sanjeok_skill_hud_renderer"))
	sources += str(_cached(registry, "stage3_boss_skill_state")) + str(_cached(registry, "stage3_boss_skill_hud_renderer"))
	sources += str(_cached(registry, "stage4_ponk_skill_state")) + str(_cached(registry, "stage4_ponk_boss_skill_hud_renderer"))
	# 2·5·6·7층 카드 레일(실플레이 7차, 2026-09-16): 표시 rect 가 바뀌면(카드 획득·셔플·각성) 목록을 다시 만든다.
	sources += str(_cached(registry, "stage2_boss_skill_state")) + str(_cached(registry, "stage5_hongryun_state"))
	sources += str(_cached(registry, "stage6_tetriser_state")) + str(_cached(registry, "stage7_akamu_state"))
	# 원숭의 숲(2층 이벤트 전투) 카드 레일: 원숭이 상태/렌더러 + 조우 식별자(같은 2층 owner 로 전환된다).
	sources += str(_cached(registry, "tower_monkey_combat_state")) + str(_cached(registry, "tower_monkey_skill_hud_renderer")) + MonkeyIdentity.skill_variant(registry, stage, "")
	for renderer_key in ["stage1_dalji_boss_skill_hud_renderer", "stage1_gaksital_boss_skill_hud_renderer", "stage1_pododaejang_boss_skill_hud_renderer", "tower_sanjeok_skill_hud_renderer", "stage3_boss_skill_hud_renderer", "stage4_ponk_boss_skill_hud_renderer", "stage2_boss_skill_hud_renderer", "stage5_hongryun_boss_skill_hud_renderer", "stage6_tetriser_boss_skill_hud_renderer", "stage7_akamu_boss_skill_hud_renderer", "tower_monkey_skill_hud_renderer"]:
		var renderer := _cached(registry, renderer_key)
		if renderer != null:
			sources += str(hash(renderer.get("hud_obstacle_rects")))
	var key := "%s|%s|%s|%s|%s|%d|%d|%s|%s|%d|%s" % [
		owner, width, height, view, character, slots, capacity,
		str(stage) + ":" + str(Reader.get_value(owner, "stage_boss_variant", "")) + ":" + str(Reader.get_value(owner, "stage1_boss_variant", "")), hash(levels), revision, pet_key + str(hud) + str(ember) + sources + form + str(form_renderer)]
	if key == _key:
		return _context
	var result := {"selected_character_type": character, "max_slots": slots, "item_capacity": capacity, "skill_form": form}
	if form_renderer != null:
		var skill_context: Dictionary = form_renderer.build_skill_orb_context({"transformed": true, "mounted": true}, 0.0, null,
			{"gauge_gap": Field.PLAYER_SKILL_ORB_GAUGE_GAP})
		result["skill_geometry"] = Field.get_skill_geometry(skill_context)
	if hud != null:
		var layout: Dictionary = _view.build_game_layout(view, width, height)
		var draw_context := _pillar.build_scene_context(owner, view, layout, 0.0)
		var surface: Dictionary = hud.build_hud_obstacle_cards(draw_context, registry)
		var card: Rect2 = surface.get("tray", Rect2())
		if card.has_area():
			var scale := float(layout.game_size.y) / height
			result["boss_card_top_limit"] = (card.position.y - float(layout.game_offset.y)) / scale - 8.0
			result["boss_card_size"] = card.size / scale
			var cards: Array[Dictionary] = []
			for entry in surface.get("cards", []):
				var item: Dictionary = entry.duplicate()
				var rect: Rect2 = item.rect
				item.rect = Rect2((rect.position - layout.game_offset) / scale, rect.size / scale)
				cards.append(item)
			result["boss_cards"] = cards
	_context = result
	_key = key
	build_count += 1
	return _context

func _active_form(registry: Object, pet: Object) -> String:
	var mythic := _cached(registry, "mythic_item_runtime")
	if mythic != null:
		if mythic.has_method("is_horn_strawberry_transformed") and mythic.is_horn_strawberry_transformed():
			return "horn_strawberry"
		if mythic.has_method("is_odins_eye_transformed") and mythic.is_odins_eye_transformed():
			return "odins_eye"
	if pet != null and pet.has_method("is_baekrin_mount_active") and pet.is_baekrin_mount_active():
		return "baekrin_mount"
	return ""

func _cached(registry: Object, key: String) -> Object:
	if registry != null and registry.has_method("get_cached_instance"):
		return registry.get_cached_instance(key)
	return null
