extends RefCounted

const Spec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const Drawer := preload("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const UiLayout := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const OrbLayout := preload("res://scripts/hud/smasher_skill_orb_layout.gd")
const Dalji := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd")
const Gaksital := preload("res://scripts/stages/stage1/stage1_gaksital_boss_skill_hud_renderer.gd")
const Podo := preload("res://scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd")
const Hongryun := preload("res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd")
const Tetriser := preload("res://scripts/stages/stage6/stage6_tetriser_boss_skill_hud_renderer.gd")
const Akamu := preload("res://scripts/stages/stage7/stage7_akamu_boss_skill_hud_renderer.gd")
const Minotaur := preload("res://scripts/stages/stage8/stage8_minotaur_boss_skill_hud_renderer.gd")
const IDS := ["cotton_throw", "heart_beam", "deadly_hug", "cotton_bomb", "tear_shower", "mirror_world", "rabbit_projectile"]


static func context_for(view: Vector2, character: String, count: int, slots: int = 5) -> Dictionary:
	var context: Dictionary = ViewLayout.new().build_game_layout(view, 760.0, 750.0)
	context.merge({"current_stage": 3, "height": 750.0, "width": 760.0,
		"selected_character_type": character, "time_seconds": 2.0,
		"runtime_skill_levels": {"common_swiftness": 1, "dash_lightweight": 1, "physique_posture": 1},
		"skill_config_snapshot": {"max_slots": slots},
		"stage3_boss_skill_hud_show_boss_gauge": false})
	var skills: Array = []
	for i in range(count):
		skills.append({"id": IDS[i % IDS.size()], "status": "ready" if i == 0 else "charging", "progress": 0.45,
			"cooldown_remaining": float(i), "ready": i == 0})
	for prefix: String in ["stage1_dalji", "stage1_gaksital", "stage1_pododaejang", "stage3", "stage4", "stage5", "stage6", "stage7"]:
		context[prefix + "_boss_skill_hud_active"] = true
		context[prefix + "_boss_skill_hud_skills"] = skills.duplicate(true)
	Drawer.new()._sync_boss_card_avoid_rect_for_boss_hud(context, null, context.game_offset, context.game_size)
	return context


static func metrics_for(context: Dictionary, count: int) -> Dictionary:
	return Spec.fit_tray_card_metrics(Spec.get_card_metrics(context.game_offset.x), context, count, context.boss_skill_card_avoid_rect)


static func run(check: Callable) -> Array:
	var rows: Array = []
	var shrunk := 0
	for view: Vector2 in [Vector2(2020, 1246), Vector2(1456, 1086), Vector2(3840, 2160)]:
		for character: String in ["smasher", "viper"]:
			for count: int in [3, 4, 5, 7]:
				var context := context_for(view, character, count)
				var metrics := metrics_for(context, count)
				context.current_stage = 1
				var layout: Dictionary = Dalji.new().build_card_layout(context)
				var stack := Spec.get_stack_rect(layout.get("rects", []))
				var tray := Spec.get_tray_rect(stack, context)
				var orbs: Rect2 = context.boss_skill_orb_cluster_rect
				var strip: Rect2 = context.boss_skill_card_owned_strip_rect
				var currency := Rect2(0, context.game_offset.y, context.game_offset.x,
					48.0 * context.game_size.y / 750.0)
				var label := "R1/R5 %s %s cards=%d" % [view, character, count]
				check.call(not tray.intersects(orbs) and orbs.position.y - tray.end.y >= 8.0 - 0.01, label + " orb gap >= 8px")
				check.call(not tray.intersects(currency), label + " currency clear")
				check.call(not strip.has_area() or not tray.intersects(strip), label + " owned strip clear")
				check.call(tray.position.y >= float(metrics.top_limit) - 0.01, label + " top limit")
				check.call(stack.size.x >= Spec.CARD_MIN_SIZE.x and metrics.card_size.y >= Spec.CARD_MIN_SIZE.y, label + " minimum card size")
				check.call(tray.size.x <= context.game_offset.x * Spec.TRAY_MAX_PILLAR_WIDTH_RATIO + 0.01, label + " narrow chrome")
				if count == 4 and character == "smasher" and view.x != 1456:
					check.call(is_equal_approx(metrics.fit, 1.0), label + " move before shrink fit=1")
				if count == 5 and view.x == 3840:
					check.call(is_equal_approx(metrics.fit, 1.0), label + " five cards retain size")
				if count == 7 and metrics.fit < 1.0:
					shrunk += 1
				rows.append({"view": [view.x, view.y], "character": character, "count": count, "fit": metrics.fit,
					"gap_px": orbs.position.y - tray.end.y, "card_size": [metrics.card_size.x, metrics.card_size.y],
					"tray": rect_json(tray), "orbs": rect_json(orbs), "top_limit": metrics.top_limit})
	check.call(shrunk >= 2, "R1 seven-card dense layouts use fit < 1")
	check.call(Spec.TRAY_SIDE_INSET <= 0.08 and Spec.TRAY_CAP_INSET <= 0.16, "R3 source-measured slim insets")
	_verify_consumers(check)
	_verify_reverse(check)
	return rows


static func _verify_consumers(check: Callable) -> void:
	var context := context_for(Vector2(3840, 2160), "smasher", 5)
	var baseline := Rect2()
	var owners: Array = [[Dalji.new(), 1], [Gaksital.new(), 1], [Podo.new(), 1], [Hongryun.new(), 5], [Tetriser.new(), 6], [Akamu.new(), 7]]
	for row: Array in owners:
		context.current_stage = row[1]
		context["stage1_boss_variant"] = "pododaejang" if row[0] is Podo else "gaksital" if row[0] is Gaksital else "dalji"
		var layout: Dictionary = row[0].build_card_layout(context)
		var tray := Spec.get_tray_rect(Spec.get_stack_rect(layout.get("rects", [])), context)
		check.call(tray.has_area(), "R1 consumer returns cards stage=%d" % row[1])
		if baseline.has_area():
			check.call(tray.is_equal_approx(baseline), "R1 consumers share fitted geometry stage=%d" % row[1])
		baseline = tray
	check.call(Minotaur.new().build_card_layout(context).is_empty(), "R1 stage8 keeps its no-card stub")
	# Sixth slot uses its production angle correction, not an inferred five-orb arc.
	var six := context_for(Vector2(3840, 2160), "viper", 7, 6)
	var ui := UiLayout.new()
	var geometry: Dictionary = ui.build_layout(six.game_offset, six.game_size, six)
	var expected := OrbLayout.new().get_cluster_bounds(geometry.left_center, geometry.orb_radius, geometry.scale_factor, ui.build_skill_orb_context(six, null))
	check.call(six.boss_skill_card_avoid_rect == expected, "R1 six-slot production orb geometry")
	var panel := Rect2(expected.position - Vector2(0, 80), Vector2(100, 50))
	six["commando_firearm_panel_rect"] = panel
	Drawer.new()._sync_boss_card_avoid_rect_for_boss_hud(six, null, six.game_offset, six.game_size)
	check.call(six.boss_skill_card_avoid_rect.encloses(expected) and six.boss_skill_card_avoid_rect.encloses(panel), "R1 merge preserves GRT-023 firearm panel")
	check.call(six.commando_firearm_panel_rect == panel, "R1 legacy firearm key unchanged")


static func _verify_reverse(check: Callable) -> void:
	var bad := GDScript.new()
	bad.source_code = FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd").replace(
		"_boss_card_cluster_rect.merge(panel) if panel.has_area() else _boss_card_cluster_rect", "panel")
	check.call(bad.reload() == OK, "R1 reverse producer compiles")
	var context := context_for(Vector2(3840, 2160), "smasher", 7)
	bad.new()._sync_boss_card_avoid_rect_for_boss_hud(context, null, context.game_offset, context.game_size)
	context.current_stage = 1
	var layout: Dictionary = Dalji.new().build_card_layout(context)
	var tray := Spec.get_tray_rect(Spec.get_stack_rect(layout.get("rects", [])), context)
	var detected := tray.intersects(context.boss_skill_orb_cluster_rect)
	check.call(detected, "R1 RED firearm-only copy overlaps actual orb cluster")
	if detected:
		print("FB24_D_REV2_REVERSE_MERGE: RED detected tray intersects orb cluster")


static func rect_json(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]
