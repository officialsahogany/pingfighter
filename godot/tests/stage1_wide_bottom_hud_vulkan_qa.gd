extends "res://tests/stage1_playfield_width_fx_clip_smoke.gd"

const Gauge := preload("res://scripts/hud/sustained_timer_gauge_drawer.gd")
const DashBody := preload("res://scripts/hud/pillar_dash_orb_body_renderer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
var _pw8_report: Dictionary = {"sprites": [], "timers": []}

func _capture(label: String) -> Image:
	if label != "serve":
		return await super._capture(label)
	Gauge.receipts_enabled = true
	var item: Object = _module("active_item_runtime").effect_controller
	item.set("magnet_field_active", true)
	item.set("magnet_field_timer_frames", 360.0)
	item.set("magnet_field_initial_timer_frames", 480.0)
	var chosik: Object = _module("dalji_vision_chosik_state")
	chosik.set("tops", [{"x": 850.0, "y": 500.0, "age": 2.0, "lifetime": 7.0}])
	var resources: Object = _module("battle_resources")
	var actor: Object = _module("stage1_actor_renderer").player_renderer
	var animation: Object = _module("actor_animation_state").player_state
	Loader.load_imported_texture("res://assets/ui/skill_cutin/viper_phantom_kick_cutin_sheet.png")
	for character in ["smasher", "viper", "soldier", "blacksmith", "optimus"]:
		_main.set("selected_character_type", character)
		# Source and import hashes are checked by the external cache receipt. Avoid
		# decoding LFS pointers in this sparse QA tree; production loaders share this cache.
		for spec: Dictionary in resources._get_player_texture_specs(character, false):
			if spec.has("path") and str(spec.path).ends_with(".png"):
				Loader.load_imported_texture(str(spec.path))
		resources.prewarm_player_textures({"selected_character_type": character})
		_main.set("battle_textures", resources.get_resource_cache())
		_main.set("player_speed", 0.0)
		await super._capture("pw8_" + character)
		_measure_sprite(actor, character + "_idle_0")
		# Optimus currently has an idle sheet and a procedural moving fallback.
		for motion in (["idle"] if character == "optimus" else ["idle", "left", "right"]):
			_main.set("player_speed", 0.0 if motion == "idle" else (-6.0 if motion == "left" else 6.0))
			for frame in range(8):
				animation.set("idle_frame", frame)
				animation.set("sprite_frame", frame)
				animation.set("anim_clock", float(frame) * 0.21)
				_main.queue_redraw()
				await process_frame
				await RenderingServer.frame_post_draw
				_measure_sprite(actor, character + "_" + motion + "_" + str(frame))
		animation.reset()
	# Smasher's accepted sprite includes its riding cloud; also check the live Nimbus skill path.
	_main.set("selected_character_type", "smasher")
	_main.set("player_speed", 0.0)
	resources.prewarm_player_textures({"selected_character_type": "smasher"})
	_main.set("battle_textures", resources.get_resource_cache())
	var nimbus: Object = _module("smasher_nimbus_ride_state")
	nimbus.apply_snapshot({"state": 2, "offset_y": 1.0}, _main.get("player_pos"), Vector2(155, 50))
	await super._capture("pw8_nimbus")
	_measure_sprite(actor, "smasher_nimbus")
	nimbus.reset()
	var center: Vector2 = Pillar.get_field_anchors(1334, 750, "smasher").player_dash_center
	var quad := DashBody.new().get_state_atlas_draw_rect(center, Pillar.PILLAR_ORB_RADIUS_BASE)
	var atlas: Texture2D = load(preload("res://scripts/resources/battle_core_texture_paths.gd").DASH_ORB_STATE_ATLAS_TEXTURE_PATH)
	var source := atlas.get_image()
	if source.is_compressed():
		source.decompress()
	var alpha := Rect2i()
	for column in range(3):
		var used := source.get_region(Rect2i(column * 240, 0, 240, 240)).get_used_rect()
		alpha = alpha.merge(used) if alpha.has_area() else used
	var orb_alpha := Rect2(quad.position + Vector2(alpha.position) / 240.0 * quad.size, Vector2(alpha.size) / 240.0 * quad.size)
	for route in [&"magnet_field", &"dalji_vision_chain_top"]:
		_expect(Gauge.receipts.has(route), "production timer route drew " + str(route))
		if not Gauge.receipts.has(route):
			continue
		var receipt: Dictionary = Gauge.receipts[route]
		var channel: Rect2 = receipt.channel
		var chrome := Gauge.get_duration_gauge_chrome_bounds(channel)
		var gap := orb_alpha.position.x - chrome.end.x
		_expect(gap >= 12.0 and not chrome.intersects(orb_alpha), "timer frame clears orb alpha")
		_expect(channel.position.x < 1000.0, "timer uses wide shared anchor")
		_pw8_report.timers.append({"route": route, "row": receipt.row, "channel": _rect_data(channel), "chrome": _rect_data(chrome), "orb_alpha": _rect_data(orb_alpha), "gap": gap, "overlap": _overlap_area(chrome, orb_alpha)})
	_expect(_pw8_report.timers.size() == 2 and _pw8_report.timers[0].row != _pw8_report.timers[1].row, "simultaneous item and Chosik occupy separate rows")
	_pw8_report["resolution"] = [_view.x, _view.y]
	_pw8_report["player_y"] = _main.get("player_pos").y
	var path := "res://.godot/pw8/geometry_%dx%d.json" % [_view.x, _view.y]
	FileAccess.open(path, FileAccess.WRITE).store_string(JSON.stringify(_pw8_report, "  "))
	print("PW8_VULKAN geometry=", path, " sprites=", _pw8_report.sprites.size(), " timers=", _pw8_report.timers.size())
	# Existing wrapper also requires its inherited pixel evidence marker.
	print("PW2_B_PIXEL PW8 production sprites and timers measured")
	return await super._capture(label)

func _measure_sprite(actor: Object, character: String) -> void:
	var receipt: Dictionary = actor.sprite_renderer.get_last_drawn_sprite()
	_expect(not receipt.is_empty(), "production sprite receipt " + character)
	if receipt.is_empty():
		return
	var texture: Texture2D = receipt.texture
	var image := texture.get_image()
	if image.is_compressed():
		image.decompress()
	var region: Rect2 = receipt.region
	var alpha := image.get_region(Rect2i(region)).get_used_rect()
	var dest: Rect2 = receipt.dest_rect
	var bottom := dest.position.y + float(alpha.end.y) / region.size.y * dest.size.y
	var clearance := 750.0 - bottom
	_expect(alpha.has_area() and clearance >= 4.0, "sprite alpha bottom has 4px clearance " + character + " actual=" + str(clearance))
	_pw8_report.sprites.append({"character": character, "texture": texture.resource_path, "region": _rect_data(region), "alpha": _rect_data(Rect2(alpha)), "dest": _rect_data(dest), "bottom": bottom, "clearance": clearance})
