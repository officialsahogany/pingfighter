extends "res://tests/molewang_vision_tunnel_raid_battle_visual_qa.gd"

# Real main.tscn, pillar HUD, tooltip overlay and reward-pick drawer. The base
# fixture owns save isolation, viewport captures and graceful shutdown.
const Common := preload("res://scripts/characters/common_skill_catalog.gd")
const PlayerRuntime := preload("res://scripts/characters/player_character_runtime.gd")
const TowerRewardPick := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const SlotRenderer := preload("res://scripts/hud/smasher_skill_orb_slot_renderer.gd")
const ORB_PATH := "res://assets/sprites/skills/molewang_vision_tunnel_raid_skill_orb_watercolor_unified_v1.png"
const MANUAL_PATH := "res://assets/sprites/perks/molewang_vision_tunnel_raid_manual_icon_imagegen_v1.png"
const VISION_IDS := ["molewang_vision_tunnel_raid", "dalji_vision_chain_top", "gaksital_vision_fan_throw",
	"cheongringwi_vision_dragon_torrent", "yeonmyo_vision_bonghongwe"]


class ProxyRegistry:
	extends RefCounted
	var base: Object
	var flow: Object
	func get_instance(key: String) -> Object:
		return flow if key == "tower_ascent_flow_owner" else base.get_instance(key)
	func get_cached_instance(key: String) -> Object:
		return flow if key == "tower_ascent_flow_owner" else base.get_cached_instance(key)


class CaptureFlow:
	extends RefCounted
	func get_reward_pick_context() -> Dictionary:
		return {"node_resolution_id": "molewang_icon_qa", "boss_slot_id": "floor_02_molewang"}
	func get_run_state_snapshot() -> Dictionary:
		return {"muhon": 100, "gold": 0, "chance_gems": 3}
	func _get_effective_muhon_cost(cost: int) -> int:
		return cost
	func finalize_reward_pick(_vision_boss_slot_id: String = "") -> Dictionary:
		return {"accepted": true, "applied": true}


class CaptureOffer:
	extends RefCounted
	func build_offer(_context: Dictionary, _owner: Object, _registry: Object,
		_roll_overrides: Dictionary = {}, _reroll_counter: int = 0) -> Dictionary:
		var choices: Array = []
		for id: String in ["unlock_molewang_vision_tunnel_raid", "unlock_yeonmyo_vision_bonghongwe", "unlock_dalji_vision_chain_top"]:
			var choice := Common.get_unlock_perk_data(id)
			choice["id"] = id
			choice["reward_pick_kind"] = "vision"
			choice["reward_pick_cost"] = 0
			choices.append(choice)
		return {"accepted": true, "boss_slot_id": "floor_02_molewang", "offer_generation": 0, "choices": choices}


func _run() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--stage="):
			_stage = int(arg.trim_prefix("--stage="))
		elif arg.begins_with("--character="):
			_character = arg.trim_prefix("--character=")
	_expect(DisplayServer.get_name() != "headless", "icon capture requires a real window")
	_expect(RenderingServer.get_current_rendering_driver_name() == "vulkan", "icon capture requires Vulkan")
	var isolated_user := OS.get_environment("APPDATA").replace("\\", "/")
	if not isolated_user.contains("molewang_icon_qa/runner_") or not OS.get_user_data_dir().replace("\\", "/").begins_with(isolated_user + "/"):
		push_error("Use the icon QA wrapper with its isolated APPDATA")
		quit(1)
		return
	var before := Isolation.canonical_hashes()
	AudioServer.set_bus_mute(0, true)
	var run_id := "icons_s%d_%s_%d_%d" % [_stage, _character, OS.get_process_id(), Time.get_ticks_usec()]
	output_directory = "res://.tmp/molewang_icon_qa".path_join(run_id)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output_directory))
	TowerFixture.begin_legacy_campaign()
	var selection: Node = root.get_node("GameSelectionState")
	selection.set_character({"id": _character, "runtime_id": _character, "name": _character})
	selection.set_stage(_stage)
	selection.set_league_mode("champion")
	selection.request_skip_battle_logo_once()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var owner: Node = packed.instantiate()
	if Isolation.install(owner, run_id).is_empty():
		owner.free()
		push_error("icon QA save isolation failed")
		quit(1)
		return
	root.add_child(owner)
	current_scene = owner
	var deadline := Time.get_ticks_msec() + 300000
	while Time.get_ticks_msec() < deadline:
		if owner._is_boot_warmup_finished() and owner._is_battle_initialized() and owner._is_mobile_touch_scene_ready():
			break
		await process_frame
	_expect(owner._is_boot_warmup_finished() and owner._is_battle_initialized(), "production battle startup completes")
	var registry: Object = owner.get("gameplay_modules")
	var runtime := PlayerRuntime.new()
	var config: Object = registry.get_instance(runtime.get_skill_config_key(_character))
	var equipped: Array = config.get("equipped_skills")
	equipped.clear()
	for id: String in VISION_IDS:
		_expect(bool(config.unlock_and_equip_skill(id)), "production equip: " + id)
	owner.set("special_gauge", 500.0)
	var view_layout: Object = registry.get_instance("battle_view_layout")
	view_layout.apply_display_mode(root, "windowed")
	owner.set_process(false)
	owner.set_physics_process(false)
	root.mode = Window.MODE_WINDOWED
	root.size = _view
	owner.set("ball_active", true)
	registry.get_instance("stage_landing_intro").update(10.0, registry)
	registry.get_instance("stage_ball_spawn_intro").reset()
	registry.get_instance("round_flow_state").begin_serve(Time.get_ticks_msec() - 5000)
	for _frame in range(6):
		await process_frame
	var hover: Object = registry.get_instance("skill_orb_tooltip_hover_state")
	var slots: Array = hover.get_skill_orb_slots(owner, registry)
	_expect(slots.size() == 5, "production HUD lays out five equipped orbs")
	var target_slot: Dictionary = {}
	for slot: Dictionary in slots:
		if str(slot.get("skill_name", "")) == SKILL_ID:
			target_slot = slot
	_expect(not target_slot.is_empty(), "Molewang orb has real hover geometry")
	var map_key := runtime.get_skill_icon_texture_key(_character)
	var icons: Dictionary = owner.get(map_key) if not map_key.is_empty() else {}
	var resolved: Texture2D = SlotRenderer.new()._resolve_skill_icon_texture(SKILL_ID, icons)
	_expect(resolved != null and resolved.resource_path == ORB_PATH, "HUD resolves accepted v2 via production map/fallback")
	var accepted: Image = await _capture(owner, "01_five_orb_hud")
	if not map_key.is_empty() and not target_slot.is_empty():
		var marker_image := Image.create(256, 256, false, Image.FORMAT_RGBA8)
		marker_image.fill(Color.MAGENTA)
		var marker := ImageTexture.create_from_image(marker_image)
		icons[SKILL_ID] = marker
		var reversed: Image = await _capture(owner, "02_hud_reverse_marker")
		icons[SKILL_ID] = resolved
		var restored: Image = await _capture(owner, "03_hud_restored")
		var center: Vector2 = target_slot.get("center", Vector2.ZERO)
		var radius := float(target_slot.get("radius", 0.0))
		var rect := Rect2(center - Vector2.ONE * radius * 0.65, Vector2.ONE * radius * 1.3)
		# Hover geometry is in canvas units; the viewport capture is framebuffer pixels.
		var pixel_rect: Rect2 = root.get_final_transform() * rect
		var changed := _changed_ratio(accepted, reversed, Vector2.ZERO, 1.0, pixel_rect)
		var returned := _changed_ratio(accepted, restored, Vector2.ZERO, 1.0, pixel_rect)
		_expect(changed > 0.30 and returned < 0.12, "real HUD pixel source changes and restores")
		print("molewang icon reverse changed=%.4f restored=%.4f" % [changed, returned])
	var driver: Object = registry.get_instance("battle_scene_skill_tooltip_driver")
	for _attempt in range(7):
		driver.cycle_gamepad_tooltip(owner, registry)
		if str(hover.get_gamepad_selected_skill_name()) == SKILL_ID:
			break
	_expect(str(hover.get_gamepad_selected_skill_name()) == SKILL_ID, "production gamepad route selects Molewang tooltip")
	driver.queue_tooltip_overlay_redraw(owner, registry)
	await create_timer(0.25).timeout
	driver.queue_tooltip_overlay_redraw(owner, registry)
	await _capture(owner, "04_orb_tooltip")
	driver.hide_tooltip_overlay(registry)
	# Capture the acquisition surface with the offered manuals still unowned.
	equipped.clear()
	var proxy := ProxyRegistry.new()
	proxy.base = registry
	proxy.flow = CaptureFlow.new()
	var reward := TowerRewardPick.new()
	reward.set("_offer_builder", CaptureOffer.new())
	_expect(reward.start(owner, proxy, Callable()), "production reward pick starts")
	var loot: Object = registry.get_instance("victory_loot_phase_state")
	loot.set("active", true)
	loot.set("_reward_pick_state", reward)
	reward.update(1.0)
	var renderer: Object = registry.get_instance("runtime_perk_icon_renderer")
	var warm_textures: Dictionary = renderer.get("_texture_cache")
	_expect(warm_textures.has(MANUAL_PATH), "boot prewarm prepared the manual before reward drawing")
	var manual_source: Dictionary = renderer._get_icon_source("unlock_molewang_vision_tunnel_raid")
	_expect(renderer._get_static_path("unlock_molewang_vision_tunnel_raid") == MANUAL_PATH, "reward source resolves the accepted book")
	_expect(manual_source.get("texture") != null, "reward book is already prewarmed")
	await _capture(owner, "05_reward_pick_manual")
	var summary := {"stage": _stage, "character": _character, "view": [_view.x, _view.y],
		"driver": RenderingServer.get_current_rendering_driver_name(), "orb": ORB_PATH, "manual": MANUAL_PATH,
		"slots": slots, "failures": failures, "accepted_sha256": FileAccess.get_sha256(ORB_PATH)}
	var output := FileAccess.open(output_directory.path_join("summary.json"), FileAccess.WRITE)
	output.store_string(JSON.stringify(summary, "\t"))
	output.close()
	reward.reset()
	loot.set("active", false)
	loot.set("_reward_pick_state", null)
	if failures.is_empty():
		print("molewang_vision_tunnel_raid_icon_visual_qa: ok stage=%d character=%s viewport=1920x1080 HUD=5 tooltip=1 reward=1" % [_stage, _character])
	await _finish(owner, before)
