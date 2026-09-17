extends SceneTree

const ActiveItemCatalog := preload("res://scripts/items/active_item_catalog.gd")
const ActiveItemHudSlotIconRenderer := preload("res://scripts/hud/active_item_hud_slot_icon_renderer.gd")
const ActiveItemHudVisuals := preload("res://scripts/hud/active_item_hud_visuals.gd")
const GrenadeRenderer := preload("res://scripts/items/active_item_throw_grenade_renderer.gd")
const FlareRenderer := preload("res://scripts/items/active_item_throw_flare_renderer.gd")
const DynamiteRenderer := preload("res://scripts/items/active_item_throw_dynamite_renderer.gd")
const TearGasRenderer := preload("res://scripts/items/active_item_throw_tear_gas_renderer.gd")

const CAPTURE_PATH := "res://../.tmp/active_item_throw_projectile_icon_identity_vulkan.png"
const WINDOW_SIZE := Vector2i(760, 360)
const ITEM_IDS: Array[String] = ["dynamite", "grenade", "flare", "tear_gas"]
const COLUMN_CENTERS: Array[float] = [105.0, 285.0, 475.0, 655.0]


class ProjectileIconIdentityProbe:
	extends Node2D

	var catalog := ActiveItemCatalog.new()
	var icon_renderer := ActiveItemHudSlotIconRenderer.new()
	var visuals := ActiveItemHudVisuals.new()
	var grenade_renderer := GrenadeRenderer.new()
	var flare_renderer := FlareRenderer.new()
	var dynamite_renderer := DynamiteRenderer.new()
	var tear_gas_renderer := TearGasRenderer.new()
	var draw_count := 0

	func _ready() -> void:
		visuals.prewarm_catalog_icons()
		for item_id: String in ITEM_IDS:
			icon_renderer.prewarm_item_icon(catalog.build_item_by_name(item_id), visuals)
		grenade_renderer.prewarm_assets()
		flare_renderer.prewarm_assets()
		dynamite_renderer.prewarm_assets()
		tear_gas_renderer.prewarm_assets()

	func _draw() -> void:
		draw_count += 1
		draw_rect(Rect2(Vector2.ZERO, Vector2(WINDOW_SIZE)), Color("0c1422"), true)
		draw_string(ThemeDB.fallback_font, Vector2(28.0, 37.0), "HUD ICON = LIVE PROJECTILE", HORIZONTAL_ALIGNMENT_LEFT, 520.0, 23, Color("f0d698"))
		draw_string(ThemeDB.fallback_font, Vector2(28.0, 72.0), "CATALOG ICON", HORIZONTAL_ALIGNMENT_LEFT, 160.0, 15, Color("9eafc8"))
		draw_string(ThemeDB.fallback_font, Vector2(28.0, 228.0), "RUNTIME DRAW", HORIZONTAL_ALIGNMENT_LEFT, 160.0, 15, Color("9eafc8"))

		for index: int in range(ITEM_IDS.size()):
			var center_x: float = COLUMN_CENTERS[index]
			var column_rect := Rect2(center_x - 78.0, 84.0, 156.0, 248.0)
			draw_rect(column_rect, Color("17243a"), true)
			draw_rect(column_rect, Color("7b6842"), false, 1.0)
			var slot_rect := Rect2(center_x - 32.0, 105.0, 64.0, 64.0)
			draw_rect(slot_rect, Color("101a2a"), true)
			draw_rect(slot_rect, Color("a78348"), false, 2.0)
			icon_renderer.draw_icon(self, slot_rect, catalog.build_item_by_name(ITEM_IDS[index]), 1.0, visuals)
			draw_string(ThemeDB.fallback_font, Vector2(center_x - 70.0, 193.0), ITEM_IDS[index], HORIZONTAL_ALIGNMENT_CENTER, 140.0, 14, Color("e7edf7"))

		grenade_renderer.draw_grenades(self, [{"position": Vector2(COLUMN_CENTERS[1], 278.0), "rotation_degrees": 0.0, "trail": []}], Vector2.ZERO)
		flare_renderer.draw_flares(self, [{"position": Vector2(COLUMN_CENTERS[2], 278.0), "rotation_degrees": 0.0, "arrived": false, "trail": []}], Vector2.ZERO)
		dynamite_renderer.draw_dynamites(self, [{"position": Vector2(COLUMN_CENTERS[0], 278.0), "rotation_degrees": 0.0, "trail": []}], Vector2.ZERO)
		tear_gas_renderer.draw_tear_gas_projectiles(self, [{"position": Vector2(COLUMN_CENTERS[3], 278.0), "rotation_degrees": 0.0, "arrived": false, "trail": []}], Vector2.ZERO)


var _probe: ProjectileIconIdentityProbe
var _frame_count := 0
var _failures: Array[String] = []


func _init() -> void:
	get_root().size = WINDOW_SIZE
	_probe = ProjectileIconIdentityProbe.new()
	get_root().add_child(_probe)
	_probe.queue_redraw()


func _process(_delta: float) -> bool:
	_frame_count += 1
	if _frame_count < 5:
		return false
	_expect(_probe.draw_count > 0, "projectile identity probe should receive a live draw callback")
	if DisplayServer.get_name().to_lower().find("headless") < 0:
		var image: Image = get_root().get_texture().get_image()
		_expect(image != null and not image.is_empty(), "windowed viewport should provide a capture image")
		if image != null and not image.is_empty():
			var capture := image.get_region(Rect2i(Vector2i.ZERO, WINDOW_SIZE))
			_expect(capture.save_png(ProjectSettings.globalize_path(CAPTURE_PATH)) == OK, "projectile identity Vulkan capture should save")
	if _failures.is_empty():
		print("active_item_throw_projectile_icon_identity_visual_qa: ok")
		print("active_item_throw_projectile_icon_identity_visual_qa: capture=%s" % CAPTURE_PATH)
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
