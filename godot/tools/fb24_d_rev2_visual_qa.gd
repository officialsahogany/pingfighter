extends SceneTree

const Contract := preload("res://tests/support/fb24_d_rev2_contract.gd")
const Spec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const Tray := preload("res://scripts/stages/common/boss_skill_card_tray_drawer.gd")
const Stage3 := preload("res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd")
const Stage3Scene := preload("res://scripts/stages/stage3/stage3_pillar_scene_drawer.gd")
const Background := preload("res://scripts/stages/stage3/stage3_pillar_background.gd")
const Ui := preload("res://scripts/hud/stage1_pillar_ui_renderer.gd")
const Orbs := preload("res://scripts/hud/smasher_skill_orb_renderer.gd")
const Status := preload("res://scripts/hud/pillar_status_orb_renderer.gd")
const OrbDrawer := preload("res://scripts/hud/pillar_orb_drawer.gd")
const CorePaths := preload("res://scripts/resources/battle_core_texture_paths.gd")
const IconPaths := preload("res://scripts/resources/battle_skill_icon_paths.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const Retained := preload("res://scripts/hud/pillar_hud_retained_host.gd")
const Strip := preload("res://scripts/hud/runtime_perk_hud_strip_renderer.gd")
const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Icons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const Sockets := preload("res://scripts/ui/fb24_socket_drawer.gd")
const BEFORE_ROOT := "res://.godot/fb24_d_rev2_before/"
var failures: Array[String] = []
var output := ""
var receipts: Array = []
var reference_art: Dictionary = {}

class SkillState:
	extends RefCounted
	var context: Dictionary
	func get_hud_context(_actor: Object, _context: Dictionary) -> Dictionary:
		return {"stage3_boss_skill_hud_active": true,
			"stage3_boss_skill_hud_show_boss_gauge": false,
			"stage3_boss_skill_hud_skills": context.stage3_boss_skill_hud_skills.duplicate(true)}

class Registry:
	extends RefCounted
	var renderer: Object
	var state: Object
	func get_instance(key: String) -> Object:
		return renderer if key == "stage3_boss_skill_hud_renderer" else state if key == "stage3_boss_skill_state" else null
	func get_cached_instance(key: String) -> Object:
		return get_instance(key)

class Sheet:
	extends Node2D
	var background := Background.new()
	var ui := Ui.new()
	var scene := Stage3Scene.new()
	var registry := Registry.new()
	var strip := Strip.new()
	var catalog := Catalog.new()
	var icons := Icons.new()
	var context: Dictionary
	var bosses := false
	func _draw() -> void:
		if context.is_empty():
			return
		background.draw(self, context.view_size, context.game_offset, context.game_size, 760.0, context, 0.55)
		ui.draw(self, context.game_offset, context.game_size, 2.0, context)
		ui.draw_gold_hud(self, context.game_offset, context.game_size, context)
		strip.draw(self, context.runtime_skill_levels, catalog, icons, context.game_offset, context.game_size)
		if bosses:
			scene._draw_stage3_boss_skill_hud(self, context, registry, context.view_size, context.game_offset, context.game_size)

class Annotation:
	extends Node2D
	var tray := Rect2()
	var orbs := Rect2()
	var caption := ""
	func _draw() -> void:
		var font := ThemeDB.fallback_font
		var x := maxf(8.0, tray.position.x - 25.0)
		var color := Color(0.4, 1.0, 0.6) if orbs.position.y - tray.end.y >= 8.0 else Color(1.0, 0.3, 0.25)
		draw_line(Vector2(x, tray.end.y), Vector2(x, orbs.position.y), color, 3.0)
		for y: float in [tray.end.y, orbs.position.y]:
			draw_line(Vector2(x - 8.0, y), Vector2(x + 8.0, y), color, 3.0)
		draw_string(font, Vector2(x + 15.0, (tray.end.y + orbs.position.y) * 0.5), "%.1f px" % (orbs.position.y - tray.end.y), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, color)
		draw_string(font, Vector2(orbs.end.x + 70, 110), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 25, Color.WHITE)

func _initialize() -> void:
	output = OS.get_environment("FB24_D_EVIDENCE_DIR")
	assert(not output.is_empty())
	DirAccess.make_dir_recursive_absolute(output)
	call_deferred("_run")

func _run() -> void:
	check(RenderingServer.get_rendering_device() != null, "Vulkan required")
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	Sockets.prewarm()
	Tray.prewarm()
	var before_script: Script = load(BEFORE_ROOT + "stage3.gd")
	var before_spec: Script = load(BEFORE_ROOT + "spec.gd")
	var old_renderer: Object = before_script.new()
	old_renderer.prewarm_assets()
	var renderer := Stage3.new()
	renderer.prewarm_assets()
	var sheet := Sheet.new()
	sheet.background.prewarm_assets()
	# Optional read-only main-WIP art reference, kept out of the candidate assets.
	var reference_root := OS.get_environment("FB24_D_REFERENCE_ART_ROOT")
	if not reference_root.is_empty():
		for pair: Array in [["base_texture", "stage3_hwangyeokjeon_pillar_base_imagegen_v1.png"],
			["ambient_texture", "stage3_hwangyeokjeon_ambient_sprites_imagegen_v1.png"],
			["center_frame_texture", "stage3_hwangyeokjeon_center_frame_imagegen_v1.png"]]:
			var path := reference_root.path_join(pair[1])
			var source := Image.load_from_file(path)
			check(source != null, "read-only reference art exists")
			if source != null:
				sheet.background.set(pair[0], ImageTexture.create_from_image(source))
				reference_art[path] = FileAccess.get_sha256(path)
	var orb_drawer := OrbDrawer.new()
	while not orb_drawer.prewarm_static_layers_step():
		pass
	var status := Status.new()
	var paths: Dictionary = IconPaths.SMASHER_SKILL_ICON_PATHS.duplicate()
	paths.merge(IconPaths.VIPER_SKILL_ICON_PATHS)
	var icons: Dictionary = {}
	for key: String in paths:
		icons[key] = Loader.load_texture(paths[key])
	for key: String in ["common_swiftness", "dash_lightweight", "physique_posture"]:
		sheet.icons.prewarm_settlement_icon(key)
	root.add_child(sheet)
	sheet.ui.prepare_retained_hud(sheet)
	var annotation := Annotation.new()
	root.add_child(annotation)
	var state := SkillState.new()
	sheet.registry.state = state
	for scenario: Array in [[3840,2160,4,"smasher"], [3840,2160,5,"smasher"], [2020,1246,3,"smasher"], [2020,1246,7,"smasher"], [2020,1246,5,"viper"]]:
		var view := Vector2(scenario[0], scenario[1])
		var count: int = scenario[2]
		var character: String = scenario[3]
		root.size = Vector2i(view)
		var context := Contract.context_for(view, character, count)
		context.merge({"pillar_drawer": orb_drawer, "skill_orb_renderer": Orbs.new(), "status_orb_renderer": status,
			"skill_icons": icons, "special_gauge": 79.0, "gauge_max": 500.0, "boss_dash_visible": false,
			"gold_hud_amount": 1234, "tower_muhon_hud_visible": true, "muhon_hud_amount": 321,
			"pillar_hud_static_lod": true, "duration_fill_active": true,
			"skill_duration_pool_fill_ratios": {"soul_summon_art": 0.70},
			"skill_cooldown_remaining_ratios": {"soul_summon_art": 0.0},
			"gauge_frame_texture": Loader.load_texture(CorePaths.GAUGE_ORB_FRAME_TEXTURE_PATH),
			"gauge_orb_ki_jade_ornament_texture": Loader.load_texture(CorePaths.GAUGE_ORB_KI_JADE_ORNAMENT_TEXTURE_PATH),
			"dash_orb_state_atlas_texture": Loader.load_texture(CorePaths.DASH_ORB_STATE_ATLAS_TEXTURE_PATH),
			"skill_orb_frame_texture": Loader.load_texture(CorePaths.SKILL_ORB_FRAME_TEXTURE_PATH),
			"cluster_frame_texture": Loader.load_texture(CorePaths.VIPER_SKILL_CLUSTER_FRAME_TEXTURE_PATH if character == "viper" else CorePaths.SMASHER_SKILL_CLUSTER_FRAME_TEXTURE_PATH)})
		context.skill_config_snapshot["equipped_skills"] = ["drive", "power_smashing", "plasma", "soul_summon_art", "cleanse"] if character == "smasher" else ["shadow_step", "blade_rush", "nerve_strike", "soul_summon_art", "dive_strike"]
		var ui_layout: Dictionary = sheet.ui.layout_helper.build_layout(context.game_offset, context.game_size, context)
		status.prewarm_caches([ui_layout.orb_radius])
		sheet.context = context
		state.context = context
		annotation.hide()
		sheet.bosses = false
		var clean := await capture(sheet)
		for mode: String in ["before", "after"]:
			if mode == "before" and count not in [4, 5]:
				continue
			sheet.registry.renderer = old_renderer if mode == "before" else renderer
			sheet.bosses = true
			annotation.hide()
			var frame := await capture(sheet)
			var metrics := Contract.metrics_for(context, count)
			var stack: Rect2
			var tray: Rect2
			if mode == "before":
				var base: Dictionary = before_spec.get_card_metrics(context.game_offset.x)
				var h: float = count * (base.card_size.y + base.card_gap) - base.card_gap
				var x: float = context.game_offset.x - base.card_size.x - base.margin_x
				var y: float = before_spec.resolve_tray_stack_start_y(context.game_offset, context.game_size.y, h, base.margin_y, x, base.card_size.x, base.scale_factor, Rect2())
				stack = Rect2(x - base.card_size.x * 0.20, y, base.card_size.x, h)
				tray = before_spec.get_tray_rect(stack, context)
			else:
				var layout: Dictionary = Contract.Dalji.new().build_card_layout(context)
				stack = Spec.get_stack_rect(layout.rects)
				tray = Spec.get_tray_rect(stack, context)
			var orb_rect: Rect2 = context.boss_skill_orb_cluster_rect
			var overlap_pixels := changed_pixels(clean, frame, orb_rect)
			var painted := changed_pixels(clean, frame, tray)
			check(painted > 1000, "actual production card/tray pixels")
			if mode == "after":
				check(overlap_pixels == 0, "R1 after leaves orb-cluster pixels unchanged")
				check(orb_rect.position.y - tray.end.y >= 8.0, "R5 actual render gap")
			annotation.tray = tray
			annotation.orbs = orb_rect
			annotation.caption = "Stage 3 | %s | %d cards | %s | fit %.4f" % [character, count, mode, metrics.fit if mode == "after" else 1.0]
			annotation.show()
			annotation.queue_redraw()
			var annotated := await capture(sheet)
			var name := "%dx%d_%s_%dcards_%s" % [view.x, view.y, character, count, mode]
			check(annotated.get_size() == Vector2i(view), "acceptance resolution")
			check(annotated.save_png(output.path_join(name + ".png")) == OK, "save capture")
			receipts.append({"name": name, "view": [view.x, view.y], "tray": Contract.rect_json(tray), "orbs": Contract.rect_json(orb_rect),
				"fit": metrics.fit if mode == "after" else 1.0, "gap_px": orb_rect.position.y - tray.end.y,
				"orb_pixels_changed": overlap_pixels, "boss_pixels": painted, "retained": Retained.is_active(sheet), "soul_summon_duration_fill": 0.70})
			print("FB24_D_REV2_PIXEL %s gap=%.2f orb_delta=%d boss_pixels=%d" % [name, orb_rect.position.y - tray.end.y, overlap_pixels, painted])
	var file := FileAccess.open(output.path_join("capture_receipt.json"), FileAccess.WRITE)
	file.store_string(JSON.stringify(receipts, "\t"))
	file.close()
	if not reference_art.is_empty():
		file = FileAccess.open(output.path_join("read_only_reference_art.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(reference_art, "\t"))
		file.close()
	# Both baseline user legs must exhibit actual pixel occlusion.
	for row: Dictionary in receipts:
		if str(row.name).begins_with("3840x2160") and str(row.name).ends_with("before"):
			check(int(row.orb_pixels_changed) > 0, "baseline user overlap pixel counterproof")
	if failures.is_empty():
		print("fb24_d_rev2_visual_qa: ok")
	quit(0 if failures.is_empty() else 1)

func capture(sheet: Node2D) -> Image:
	for frame in range(4):
		sheet.queue_redraw()
		await process_frame
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func changed_pixels(a: Image, b: Image, bounds: Rect2) -> int:
	var rect := Rect2i(bounds).intersection(Rect2i(Vector2i.ZERO, a.get_size()))
	var count := 0
	for y in range(rect.position.y, rect.end.y):
		for x in range(rect.position.x, rect.end.x):
			if a.get_pixel(x, y) != b.get_pixel(x, y):
				count += 1
	return count

func check(value: bool, message: String) -> void:
	if not value:
		failures.append(message)
		push_error("FB24_D_REV2 " + message)
