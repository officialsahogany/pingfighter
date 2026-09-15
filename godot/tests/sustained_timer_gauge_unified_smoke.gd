extends SceneTree

const Gauge := preload("res://scripts/hud/sustained_timer_gauge_drawer.gd")
const Stack := preload("res://scripts/hud/horizontal_timer_gauge_stack.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const Active := preload("res://scripts/items/active_item_timer_gauge_renderer.gd")
const Recovery := preload("res://scripts/characters/smasher_recovery_renderer.gd")
const Cleanse := preload("res://scripts/characters/smasher_cleanse_renderer.gd")
const Warp := preload("res://scripts/characters/smasher_warp_gate_presentation.gd")
const Wheel := preload("res://scripts/characters/smasher_wheel_state.gd")
const Dalji := preload("res://scripts/characters/dalji_vision_chosik_renderer.gd")
const Hyeonmun := preload("res://scripts/characters/runtime_perk_hyeonmun_charyeok_renderer.gd")
const Viper := preload("res://scripts/characters/viper_skill_timer_gauge_renderer.gd")
const Horn := preload("res://scripts/items/horn_strawberry_timer_gauge_renderer.gd")
const Armor := preload("res://scripts/items/mythic_item_armor_field_renderer.gd")
const Nimbus := preload("res://scripts/characters/smasher_nimbus_ride_state.gd")
const Effects := preload("res://scripts/core/battle_playfield_effects_drawer.gd")
const Resources := preload("res://scripts/resources/battle_resources.gd")
const ROUTES := ["magnet_field", "doping_potion", "holy_barrier", "dash_boost", "vitamin_pill",
	"strange_vial", "long_boost", "recovery_boost", "cleanse_immunity", "warp_gate",
	"smasher_wheel", "dalji_vision_chain_top", "hyeonmun_charyeok", "ignition_aura",
	"dual_glitch", "horn_strawberry_mask", "adversity_armor", "nimbus_ride"]

class Registry:
	extends RefCounted
	var modules: Dictionary = {}
	func get_instance(key: String) -> Object:
		return modules.get(key)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key)

class Surface:
	extends Node2D
	var active: Object = Active.new()
	var recovery: Object = Recovery.new()
	var cleanse: Object = Cleanse.new()
	var warp: Object = Warp.new()
	var wheel: Object = Wheel.new()
	var dalji: Object = Dalji.new()
	var hyeonmun: Object = Hyeonmun.new()
	var viper: Object = Viper.new()
	var horn: Object = Horn.new()
	var armor: Object = Armor.new()
	var stack: Object = Stack.new()
	var nimbus := Nimbus.new()
	var effects := Effects.new()
	var registry := Registry.new()
	var icons: Dictionary = {}
	var route := "magnet_field"
	var field_offset := Vector2.ZERO
	var draw_count := 0
	var mixed_ops := 0

	func _draw() -> void:
		draw_count += 1
		draw_rect(Rect2(Vector2.ZERO, Vector2(get_viewport_rect().size)), Color("151a1f"))
		draw_rect(Rect2(field_offset, Vector2(760.0, 750.0)), Color("241e19"))
		draw_set_transform(field_offset)
		stack.reset()
		stack.begin_frame()
		Gauge.receipts.clear()
		if route == "mixed":
			_draw_route("recovery_boost")
			_draw_route("holy_barrier")
			_draw_route("magnet_field")
			mixed_ops = 0
			for receipt: Dictionary in Gauge.receipts.values():
				mixed_ops += int(receipt.draw_ops)
		elif route == "labels":
			_draw_route("hyeonmun_charyeok")
			_draw_route("ignition_aura")
			_draw_route("dalji_vision_chain_top")
		elif route.begins_with("ratio_"):
			Gauge.draw(self, 0, float(route.trim_prefix("ratio_")), null, "", &"gold", false, &"geometry")
		else:
			_draw_route(route)
		stack.end_frame()
		draw_set_transform(Vector2.ZERO)

	func _draw_route(key: String) -> void:
		var context := {"active": true, "timer_frames": 300.0, "initial_timer_frames": 600.0}
		if key in ROUTES.slice(0, 7):
			active.call("draw_%s_timer_gauge" % key, self, context, Gauge.claim_stack_index(stack, key))
			return
		match key:
			"recovery_boost": recovery._draw_speed_boost_timer(self, stack, 1000.0, 300.0, 600.0)
			"cleanse_immunity": cleanse._draw_immunity_timer(self, stack, 1000.0, 300.0, 600.0)
			"warp_gate": warp._draw_timer_bar(self, stack, 1000, true, 6000, 10000)
			"smasher_wheel":
				wheel.active = true
				wheel.end_msec = 1000 + Wheel.DURATION_MSEC / 2
				wheel._draw_timer_bar(self, stack, 1000)
			"dalji_vision_chain_top": dalji._draw_timer_bar(self, 0.5, 5.0, stack)
			"hyeonmun_charyeok": hyeonmun.draw(self, stack, {"active": true, "duration_ratio": 0.5, "remaining_sec": 5.0, "level_bonus": 3})
			"ignition_aura": viper.draw_ignition_aura_timer_gauge(self, stack, 0.5, 300.0, Stack.TIMER_BAR_SIZE, Stack.TIMER_BAR_MARGIN, Stack.TIMER_STACK_SPACING, key)
			"dual_glitch": viper.draw_dual_glitch_timer_gauge(self, stack, 0.5, 5.0, false, Stack.TIMER_BAR_SIZE, Stack.TIMER_BAR_MARGIN, Stack.TIMER_STACK_SPACING, key)
			"horn_strawberry_mask": horn.draw_transform_timer_gauge(self, stack, {"transformed": true, "transform_duration_sec": 60.0, "transform_timer_sec": 30.0}, Stack.TIMER_BAR_SIZE, Stack.TIMER_BAR_MARGIN, Stack.TIMER_STACK_SPACING, key)
			"adversity_armor": armor._draw_adversity_armor_timer_gauge(self, 0.5, stack, Stack.TIMER_BAR_SIZE, Stack.TIMER_BAR_MARGIN, Stack.TIMER_STACK_SPACING, key)
			"nimbus_ride":
				nimbus.apply_snapshot({"state": Nimbus.Phase.FLY, "flight_remaining_seconds": 6.0}, Vector2(300, 540), Vector2(155, 50))
				effects.draw_nimbus_timer(self, registry, {"selected_character_type": "smasher", "skill_icons": icons})

var failures: Array[String] = []
var evidence: Array[Dictionary] = []
var capture_names: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var output_dir := ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--output-dir="):
			output_dir = arg.trim_prefix("--output-dir=")
	var live := not DisplayServer.get_name().to_lower().contains("headless")
	var old_override := Language._test_locale_override
	var old_fps := Engine.max_fps
	var surface := Surface.new()
	surface.registry.modules = {"smasher_nimbus_ride_state": surface.nimbus, "horizontal_timer_gauge_stack": surface.stack}
	surface.icons = Resources.new()._load_skill_icon_map({"nimbus_ride": "res://assets/sprites/skills/smasher_nimbus_ride_skill_orb.png"})
	var cold_start := Time.get_ticks_usec()
	surface.active.prewarm_assets()
	Gauge.prewarm()
	var prewarm_usec := Time.get_ticks_usec() - cold_start
	var warm_count := Gauge.prewarm_load_count
	_expect(Gauge.frame_texture != null, "approved v1 frame must be warmed")
	Gauge.receipts_enabled = true
	root.add_child(surface)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.content_scale_size = Vector2i.ZERO
	_verify_geometry_and_order()
	for language: String in Language.SUPPORTED_LANGUAGES:
		Language.set_test_locale_override(language)
		for lod: bool in [false, true]:
			Engine.max_fps = 48 if lod else 90
			for route: String in ROUTES:
				surface.route = route
				await _render(surface, live)
				_expect(Gauge.receipts.has(route), "missing production route receipt: %s" % route)
				if not Gauge.receipts.has(route):
					continue
				var receipt: Dictionary = Gauge.receipts[route].duplicate()
				_expect(receipt.chrome_draws == 2, "v1 chrome missing: %s" % route)
				_expect(receipt.reduced_lod == lod, "LOD route mismatch: %s" % route)
				_expect(not lod or receipt.glow_draws == 0, "static LOD must omit glow only")
				_expect(lod or receipt.icon_draws == 0 or receipt.glow_draws == 1, "normal LOD must retain the warmed glow")
				_expect(receipt.label_width <= receipt.label_available_width, "label overflow: %s/%s" % [route, language])
				_expect(receipt.row == 0 and is_equal_approx(receipt.ratio, 0.5), "route changed timer ratio or row")
				if route == "nimbus_ride":
					_expect(receipt.icon_draws == 1 and surface.stack.get_index("nimbus_ride") == 0 and surface.nimbus.get_flight_remaining_seconds() == 6.0, "Nimbus must use its warmed icon and shared stack with 6/12 remaining")
				receipt["route"] = route
				receipt["language"] = language
				evidence.append(receipt)
	for ratio: float in [0.0, 0.5, 1.0]:
		surface.route = "ratio_%s" % ratio
		await _render(surface, live)
		_expect(Gauge.receipts[&"geometry"].fill_rect == Gauge.get_fill_rect(0, ratio), "live fill receipt does not match ratio geometry")
		_expect(Gauge.receipts[&"geometry"].draw_ops == (3 if ratio == 0.0 else 5), "zero fill must submit no fill primitives")
	Language.set_test_locale_override("ko")
	Engine.max_fps = 90
	surface.route = "mixed"
	await _render(surface, live)
	_expect(surface.stack.get_index("recovery_boost") == 0 and surface.stack.get_index("holy_barrier") == Stack.SUSTAINED_ROW_SPAN and surface.stack.get_index("magnet_field") == Stack.SUSTAINED_ROW_SPAN * 2, "three production routes must preserve activation order")
	var full_ops := surface.mixed_ops
	_expect(full_ops <= 53, "three-row submission budget exceeded baseline 53")
	Engine.max_fps = 48
	await _render(surface, live)
	var lod_ops := surface.mixed_ops
	_expect(full_ops - lod_ops == 3, "static LOD must remove exactly the three icon glows")
	Engine.max_fps = 90
	if live and not output_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(output_dir)
		for size: Vector2i in [Vector2i(760, 750), Vector2i(2020, 1246)]:
			root.size = size
			surface.field_offset = (Vector2(size) - Vector2(760.0, 750.0)) * 0.5
			await _capture(surface, output_dir, "mixed_%dx%d.png" % [size.x, size.y])
		Engine.max_fps = 48
		await _capture(surface, output_dir, "mixed_static_lod.png")
		Engine.max_fps = 90
		Language.set_test_locale_override("ru")
		surface.route = "labels"
		await _capture(surface, output_dir, "labels_ru.png")
	_expect(Gauge.prewarm_load_count == warm_count, "draw path attempted another frame load")
	Engine.max_fps = old_fps
	Language.set_test_locale_override(old_override)
	Gauge.receipts_enabled = false
	Gauge.receipts.clear()
	surface.queue_free()
	await process_frame
	if not output_dir.is_empty():
		var file := FileAccess.open(output_dir.path_join("receipts.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify({"cases": evidence, "captures": capture_names, "failures": failures, "prewarm_usec": prewarm_usec, "mixed_draw_ops": full_ops, "mixed_lod_draw_ops": lod_ops, "baseline_draw_ops": 53}, "\t"))
	print("SUSTAINED_GAUGE_RESULT routes=", ROUTES.size(), " cases=", evidence.size(), " failures=", failures.size(), " mixed_draw_ops=", full_ops, " prewarm_usec=", prewarm_usec)
	print("sustained_timer_gauge_unified_smoke: ok" if failures.is_empty() else "sustained_timer_gauge_unified_smoke: FAILED")
	quit(0 if failures.is_empty() else 1)

func _render(surface: Node2D, live: bool) -> void:
	var before: int = surface.draw_count
	surface.queue_redraw()
	await process_frame
	await process_frame
	if live:
		await RenderingServer.frame_post_draw
	_expect(surface.draw_count > before, "production canvas did not draw")

func _capture(surface: Node2D, output_dir: String, name: String) -> void:
	await _render(surface, true)
	await process_frame
	await RenderingServer.frame_post_draw
	var pixels := root.get_texture().get_image()
	_expect(pixels != null and pixels.get_size() == root.size and pixels.save_png(output_dir.path_join(name)) == OK, "capture failed: " + name)
	capture_names.append(name)

func _verify_geometry_and_order() -> void:
	for ratio: float in [0.0, 0.5, 1.0]:
		var fill := Gauge.get_fill_rect(0, ratio)
		_expect(is_equal_approx(fill.size.x, (Stack.TIMER_BAR_SIZE.x - 4.0) * ratio), "fill width must represent exact ratio")
		_expect(Rect2(Stack.get_timer_bar_position(0), Stack.TIMER_BAR_SIZE).encloses(fill), "fill escaped measured channel")
	var stack := Stack.new()
	stack.begin_frame()
	for index in range(3):
		_expect(Gauge.claim_stack_index(stack, str(index)) == index * Stack.SUSTAINED_ROW_SPAN, "reservation order changed")
	stack.end_frame()
	stack.begin_frame()
	_expect(Gauge.claim_stack_index(stack, "2") == Stack.SUSTAINED_ROW_SPAN * 2, "open-frame order must remain stable")
	_expect(Gauge.claim_stack_index(stack, "0") == 0, "repeated route must keep its row")
	stack.end_frame()
	_expect(stack.get_index("2") == Stack.SUSTAINED_ROW_SPAN, "expired route must compact at frame boundary")
	var previous := Gauge.get_duration_gauge_chrome_bounds(Rect2(Stack.get_timer_bar_position(0), Stack.TIMER_BAR_SIZE))
	for index in range(1, 3):
		var bounds := Gauge.get_duration_gauge_chrome_bounds(Rect2(Stack.get_timer_bar_position(index * Stack.SUSTAINED_ROW_SPAN), Stack.TIMER_BAR_SIZE))
		_expect(not previous.intersects(bounds), "v1 collars overlap")
		previous = bounds

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
		push_error(message)
