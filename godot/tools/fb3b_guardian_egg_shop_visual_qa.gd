extends SceneTree

# Targeted production shop capture, not a full battle-to-shop playthrough.
const Seal := preload("res://tests/tower_shop_item_price_table_smoke.gd")
const ShopCapture := preload("res://tools/tower_shop_screen_redesign_visual_qa.gd")
const OUTPUT := "res://.godot/codex_captures/fb3b_guardian_egg_shop/fb3b_guardian_egg_shop_1000_gold_1456x1086.png"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_fail("requires a real Vulkan window")
		return
	Seal.LanguageSettings.set_test_locale_override("ko")
	Seal.TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	get_root().size = ShopCapture.VIEW_SIZE
	get_root().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var owner := Seal.FakeOwner.new()
	var registry := Seal.FakeRegistry.new()
	registry.runtime_perk_state.soul_summoning_owned = true
	registry.lingpet_egg_runtime = Seal.LingpetEggRuntime.new()
	var economy := Seal.TowerAscentFlowEconomyProgress.new()
	economy.set("_active_owner", owner)
	economy.set("_active_registry", registry)
	economy.set("_current_node_id", "fb3b-normal-shop")
	economy.set("_node_modal_kind", "shop")
	if not economy.ensure_run_started(owner, {
		"run_id": "fb3b-vulkan", "map_seed": 3,
		"run_state": {"gold": Seal.GUARDIAN_EGG_APPROVED_GOLD_PRICE, "chance_gems": 0},
	}):
		_fail("run state did not start")
		return
	economy.set("_map_seed", 3)
	# No shelf/stock injection: same node and seed measured by the focused seal.
	var actions: Array[Dictionary] = economy.call("_build_shop_actions")
	var egg_action: Dictionary = {}
	var visual_items: Array[Dictionary] = []
	for action: Dictionary in actions:
		var item_data: Dictionary = action.get("payload", {}).get("choice", {}).get("item_data", {})
		visual_items.append(item_data)
		if str(item_data.get("name", "")) == "lingpet_egg":
			egg_action = action
	if int(egg_action.get("cost_gold", -1)) != Seal.GUARDIAN_EGG_APPROVED_GOLD_PRICE:
		_fail("normal production action did not expose the approved egg price")
		return
	var modal := ShopCapture.TowerAscentNodeModalState.new()
	modal.open("fb3b-normal-shop", "shop", economy.get_run_state_snapshot(), actions)
	modal.set_shop_owned_items(economy.call("_build_shop_owned_items"))
	var model := modal.build_view_model(Vector2(ShopCapture.VIEW_SIZE))
	var flow := ShopCapture.CaptureFlow.new()
	flow.model = model
	flow.background = load(ShopCapture.SHOP_BACKGROUND_PATH) as Texture2D
	var visuals := ShopCapture.CaptureActiveItemVisuals.new()
	if flow.background == null or not visuals.prewarm(visual_items):
		_fail("shop background or active item icon failed to prewarm")
		return
	var cards := ShopCapture.RuntimePerkOverlayRenderer.new()
	cards.prewarm_tower_shop_cells(model.get("actions", []), model.get("shop_owned_items", []), model, visuals)
	flow.context = {"card_renderer": cards, "active_item_hud_visuals": visuals}
	var renderer := ShopCapture.TowerAscentFlowRenderer.new()
	var canvas := ShopCapture.CaptureCanvas.new()
	canvas.flow = flow
	canvas.renderer = renderer
	get_root().add_child(canvas)
	canvas.queue_redraw()
	for _frame in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var debug := renderer.get_tower_shop_draw_debug_state_for_tests()
	if int(debug.get("product_count", -1)) != 7 or not bool(debug.get("within_ceiling", false)):
		_fail("production shop draw lost products or exceeded its draw budget")
		return
	var output_path := ProjectSettings.globalize_path(OUTPUT)
	if DirAccess.make_dir_recursive_absolute(output_path.get_base_dir()) != OK:
		_fail("capture directory creation failed")
		return
	var capture := get_root().get_texture().get_image()
	if capture == null or capture.is_empty() or capture.save_png(output_path) != OK:
		_fail("window capture save failed")
		return
	print("fb3b_guardian_egg_shop_visual_qa: normal_shelf seed=3 floor=1 cost=%s text=%s" % [
		egg_action.get("cost_gold"), egg_action.get("cost_text"),
	])
	print("fb3b_guardian_egg_shop_visual_qa: capture=%s" % output_path)
	print("fb3b_guardian_egg_shop_visual_qa: sha256=%s" % FileAccess.get_sha256(output_path))
	print("fb3b_guardian_egg_shop_visual_qa: vulkan=ok")
	print("fb3b_guardian_egg_shop_visual_qa: ok")
	Seal.LanguageSettings.set_test_locale_override("")
	Seal.TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	quit(0)


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
