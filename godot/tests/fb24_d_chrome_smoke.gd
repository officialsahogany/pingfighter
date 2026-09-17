extends SceneTree

const Spec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const Fb24Rev2 := preload("res://tests/support/fb24_d_rev2_contract.gd")
const Tray := preload("res://scripts/stages/common/boss_skill_card_tray_drawer.gd")
const Dalji := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd")
const Stage3 := preload("res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd")
const Language := preload("res://scripts/core/language_settings.gd")
const RunControls := preload("res://scripts/ui/main_menu_run_controls.gd")
const Overlay := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Icons := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const RewardState := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const RewardFixtures := preload("res://tools/tower_reward_pick_visual_qa.gd")
const UnifiedButton := preload("res://scripts/ui/hwangyeok_unified_button_drawer.gd")
const Sockets := preload("res://scripts/ui/fb24_socket_drawer.gd")
const Strip := preload("res://scripts/hud/runtime_perk_hud_strip_renderer.gd")
const ConfirmLayout := preload("res://scripts/ui/fb24_confirm_panel_layout.gd")
const ActivationHost := preload("res://scripts/hud/runtime_perk_hud_activation_fx_host.gd")
const ActivationState := preload("res://scripts/characters/runtime_perk_hud_activation_state.gd")
var output_dir := "user://fb24_d_qa/"
var failures: Array[String] = []
var passed := 0
var evidence: Array = []

class PillarCanvas:
	extends Node2D
	var renderer: Object
	var context: Dictionary
	var strip: Object
	var icons: Object
	var catalog: Object
	var levels: Dictionary = {}
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, context["view_size"]), Color("#111c20"))
		renderer.draw(self, context)
		if strip != null:
			strip.draw(self, levels, catalog, icons, context["game_offset"], context["game_size"])

class SocketProbe:
	extends RefCounted
	var textures := 0
	func draw_texture_rect(_texture: Texture2D, _rect: Rect2, _tile: bool, _color: Color = Color.WHITE) -> void:
		textures += 1
	func draw_circle(_center: Vector2, _radius: float, _color: Color) -> void:
		pass

class RewardCanvas:
	extends Node2D
	var state: Object
	var view_size := Vector2(2020, 1246)
	func _draw() -> void:
		state.draw(self, view_size)

class ButtonCanvas:
	extends Node2D
	var drawer: Object
	var receipt: Dictionary = {}
	func _draw() -> void:
		receipt = drawer.draw_chrome(self, Rect2(20,20,220,60),true,true,false,false,false)

func _initialize() -> void:
	if not OS.get_environment("FB24_D_EVIDENCE_DIR").is_empty():
		output_dir = OS.get_environment("FB24_D_EVIDENCE_DIR").trim_suffix("/") + "/"
	DirAccess.make_dir_recursive_absolute(output_dir)
	call_deferred("_run")

func check(value: bool, message: String) -> void:
	if value:
		passed += 1
	else:
		failures.append(message)
		push_error("FB24_D " + message)

func _capture(name: String) -> void:
	for i in range(4):
		await process_frame
	if RenderingServer.get_rendering_device() != null:
		await RenderingServer.frame_post_draw
		var im := root.get_texture().get_image()
		check(im.get_size() == root.size, name + " viewport pixels")
		check(im.save_png(output_dir + name + ".png") == OK, name + " save")

func _run() -> void:
	evidence.append({"rev2_geometry": Fb24Rev2.run(check)})
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(2020, 1246)
	Language.set_test_locale_override("ko")
	await _pillars()
	await _dialogs()
	await _rewards()
	await _button_reverse()
	_socket_seals()
	Language.set_test_locale_override("")
	var suffix := "vulkan" if RenderingServer.get_rendering_device() != null else "headless"
	var file := FileAccess.open(output_dir + "wiring_geometry_" + suffix + ".json", FileAccess.WRITE)
	check(file != null, "geometry receipt writable")
	if file != null:
		file.store_string(JSON.stringify(evidence, "\t"))
		file.close()
	print("FB24_D_CHROME PASS=%d FAIL=%d" % [passed, failures.size()])
	if failures.is_empty():
		print("fb24_d_chrome_smoke: ok")
	quit(0 if failures.is_empty() else 1)

func _pillars() -> void:
	var owner := Dalji.new()
	var production := Stage3.new()
	production.prewarm_assets()
	var canvas := PillarCanvas.new()
	root.add_child(canvas)
	var ids := ["tear_shower", "curse_chest", "psycho_ball", "cotton_throw", "cotton_bomb"]
	var cases := [[2020,1246,3], [2020,1246,5], [2020,1246,3], [2020,1246,5], [1456,1086,3]]
	var prior_height := 0.0
	for case_index in range(cases.size()):
		var row: Array = cases[case_index]
		root.size = Vector2i(row[0], row[1])
		var view := Vector2(root.size)
		var game_height := view.y
		var game_width := game_height * 760.0 / 750.0
		var offset := Vector2((view.x - game_width) * 0.5, 0)
		var skills: Array = []
		for i in range(int(row[2])):
			skills.append({"id": ids[i], "status": "ready" if i == 0 else "charging", "progress": 0.5, "name": ids[i]})
		var context := {"current_stage":3, "view_size":view, "game_offset":offset, "game_size":Vector2(game_width,game_height), "time_seconds":2.0, "stage3_boss_skill_hud_active":true, "stage3_boss_skill_hud_show_boss_gauge":false, "stage3_boss_skill_hud_skills":skills, "stage1_dalji_boss_skill_hud_active":true, "stage1_dalji_boss_skill_hud_skills":skills, "static_hud_lod":case_index == 2, "high_refresh_lod":case_index == 3}
		var layout: Dictionary = owner.build_card_layout(context)
		var stack := Spec.get_stack_rect(layout.get("rects", []))
		var tray := Spec.get_tray_rect(stack, context)
		check(tray.has_area() and Rect2(0, 0, offset.x, game_height).encloses(tray), "D1 tray inside pillar %d" % case_index)
		check(tray.encloses(stack), "D1 tray contains all cards %d" % case_index)
		var avoided := context.duplicate()
		var firearm := Rect2(0, game_height - 160, offset.x, 140)
		avoided["commando_firearm_panel_rect"] = firearm
		var avoided_stack := Spec.get_stack_rect(owner.build_card_layout(avoided).get("rects", []))
		check(not Spec.get_tray_rect(avoided_stack, avoided).intersects(firearm), "D1 expanded tray avoids firearm %d" % case_index)
		if case_index == 0:
			prior_height = tray.size.y
		if case_index == 1:
			check(tray.size.y > prior_height, "D1 5-card tray derives height")
			var constant_height_copy := Rect2(tray.position, Vector2(tray.size.x, prior_height))
			check(not constant_height_copy.encloses(stack), "D1 RED fixed-height copy rejects 5 cards")
			print("D1_REVERSE_FIXED_HEIGHT: RED detected")
		evidence.append({"case":"pillar_%d"%case_index,"tray":str(tray),"stack":str(stack),"resolution":str(view)})
		canvas.context = context
		canvas.renderer = production
		canvas.queue_redraw()
		await _capture("d1_after_%d"%case_index)
		if FileAccess.file_exists("res://.godot/fb24_d_baseline/stage3.gd") and case_index < 2:
			var baseline: Object = load("res://.godot/fb24_d_baseline/stage3.gd").new()
			baseline.prewarm_assets()
			canvas.renderer = baseline
			canvas.queue_redraw()
			await _capture("d1_before_%d"%case_index)
		if case_index == 0:
			Sockets.prewarm()
			canvas.renderer = production
			canvas.strip = Strip.new()
			canvas.catalog = Catalog.new()
			canvas.icons = Icons.new()
			canvas.icons.prewarm_assets()
			for count in [0,1,2]:
				canvas.levels = {}
				for id in ["common_swiftness", "common_bulk_up"].slice(0,count):
					canvas.levels[id] = 2
				canvas.queue_redraw()
				await _capture("rev1_pillar_%d_owned" % count)
			ActivationHost.prewarm_assets()
			var fx := ActivationHost.new()
			canvas.add_child(fx)
			fx.prepare()
			var entries: Array = canvas.strip.get_strip_entries_cached(canvas.levels, canvas.catalog)
			var strip_layout: Dictionary = canvas.strip.get_strip_layout(entries.size(), offset, context["game_size"])
			for lod in [0,1,2]:
				var activation := ActivationState.new()
				activation.notify_activation("common_swiftness", "qa", canvas.levels)
				fx.sync_from_snapshot(activation.get_snapshot(), entries, strip_layout, canvas.strip, lod == 1, lod == 2)
				check(int(fx.get_pipeline_status().get("active_count",0)) == 1, "R2 activation with socket lod %d" % lod)
				await _capture("rev1_pillar_activation_lod_%d" % lod)
			fx.queue_free()
			canvas.strip = null
	canvas.queue_free()
	await process_frame

func _dialog_deviation(overlay: Control) -> float:
	var panel := overlay.get_node("DialogPanel") as Control
	var prompt := overlay.get_node("DialogPanel/DialogMargin/DialogVBox/PromptLabel") as Control
	var buttons := overlay.get_node("DialogPanel/DialogMargin/DialogVBox/ButtonRow") as Control
	return absf(prompt.get_global_rect().merge(buttons.get_global_rect()).get_center().y - panel.get_global_rect().get_center().y)

func _dialogs() -> void:
	root.size = Vector2i(2020, 1246)
	var packed := load("res://scenes/main_menu.tscn") as PackedScene
	var shell := packed.instantiate()
	var overlay := shell.get_node("QuitConfirmOverlay") as Control
	shell.remove_child(overlay)
	shell.free()
	var host := Control.new()
	host.size = Vector2(root.size)
	root.add_child(host)
	host.add_child(overlay)
	var stack := VBoxContainer.new()
	host.add_child(stack)
	var controls := RunControls.new()
	controls.configure(host, stack, overlay, load("res://assets/fonts/NanumSquareB.ttf"))
	var vbox := overlay.get_node("DialogPanel/DialogMargin/DialogVBox") as VBoxContainer
	check(vbox.alignment == BoxContainer.ALIGNMENT_CENTER, "D2 template center alignment")
	for locale in Language.get_language_options():
		Language.set_test_locale_override(locale)
		controls.refresh_language()
		var prompt := overlay.get_node("DialogPanel/DialogMargin/DialogVBox/PromptLabel") as Label
		prompt.text = Language.translate("main_menu.quit_prompt")
		for pair in [["YesButton","main_menu.yes"],["NoButton","main_menu.no"]]:
			var button := vbox.get_node("ButtonRow/" + pair[0]) as Button
			button.text = Language.translate(pair[1])
			for state in ["normal","hover","pressed","focus"]:
				var style := button.get_theme_stylebox(state)
				check(style is StyleBoxTexture and style.texture != null, "D2 button texture " + locale + state)
		for dialog in [overlay, controls.dialog]:
			overlay.visible = dialog == overlay
			controls.dialog.visible = dialog == controls.dialog
			for i in range(4):
				await process_frame
			var deviation := _dialog_deviation(dialog)
			var button_row: Node = dialog.get_node("DialogPanel/DialogMargin/DialogVBox/ButtonRow")
			var equal_width := -1.0
			for button: Button in button_row.get_children():
				var font := button.get_theme_font("font")
				var font_size := button.get_theme_font_size("font_size")
				var text_size := Vector2(font.get_string_size(button.text,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x, font.get_height(font_size)) + Vector2.ONE * 6.0
				var text_rect := Rect2(button.get_global_rect().get_center() - text_size * 0.5,text_size)
				check(ConfirmLayout.button_safe_rect(button.get_global_rect()).grow(-6).encloses(text_rect), "R1 label safe " + locale + " " + dialog.name + " " + button.name)
				check(equal_width < 0 or is_equal_approx(equal_width,button.size.x), "R1 paired widths")
				equal_width = button.size.x
				var small := Rect2(Vector2.ZERO,Vector2(120,48))
				var small_safe := ConfirmLayout.button_safe_rect(small).grow(-6)
				check(small_safe.size.x <= 0 or small_safe.size.y <= 0 or not small_safe.encloses(Rect2(small.get_center()-text_size*0.5,text_size)),"R1 RED 120x48")
				evidence.append({"case":"R1_button","locale":locale,"dialog":str(dialog.name),"size":str(button.size),"text":button.text,"text_rect":str(text_rect),"safe_rect":str(ConfirmLayout.button_safe_rect(button.get_global_rect()))})
			check(deviation <= 6.0, "D2 center " + locale + " " + dialog.name + " " + str(deviation))
			var panel := dialog.get_node("DialogPanel") as Control
			evidence.append({"case":str(dialog.name),"locale":locale,"center_deviation_px":deviation,"panel_size":str(panel.size),"panel_minimum":str(panel.get_combined_minimum_size()),"panel_script":str(panel.get_script())})
			if locale == "ko":
				await _capture("d2_" + dialog.name + "_ko")
		if locale == "ru":
			await _capture("d2_new_journey_ru")
	Language.set_test_locale_override("ko")
	controls.refresh_language()
	controls.cancel_button.grab_focus()
	var gamepad := InputEventJoypadButton.new()
	gamepad.button_index = JOY_BUTTON_DPAD_LEFT
	gamepad.pressed = true
	check(controls.handle_confirmation_input(gamepad), "D2 production gamepad input consumed")
	check(controls.confirm_button.has_focus(), "D2 production gamepad focus moved")
	await _capture("d2_gamepad_focus")
	if RenderingServer.get_rendering_device() != null:
		var button_row := controls.dialog.get_node("DialogPanel/DialogMargin/DialogVBox/ButtonRow") as Control
		var crop := root.get_texture().get_image().get_region(Rect2i(button_row.get_global_rect().grow(6)))
		crop.resize(crop.get_width()*2,crop.get_height()*2,Image.INTERPOLATE_NEAREST)
		check(crop.save_png(output_dir + "rev1_buttons_2x.png") == OK,"R1 2x pixel crop")
	print("R1_REVERSE_120X48: RED detected all locales")
	var target := controls.dialog.get_node("DialogPanel/DialogMargin/DialogVBox") as VBoxContainer
	target.alignment = BoxContainer.ALIGNMENT_BEGIN
	for i in range(4):
		await process_frame
	check(_dialog_deviation(controls.dialog) > 6.0, "D2 RED reverted alignment")
	print("D2_REVERSE_ALIGNMENT: RED detected deviation=" + str(_dialog_deviation(controls.dialog)))
	target.alignment = BoxContainer.ALIGNMENT_CENTER
	host.queue_free()
	await process_frame

func _rewards() -> void:
	root.size = Vector2i(2020, 1246)
	Language.set_test_locale_override("ko")
	for count in [2,0]:
		for baseline in [false,true]:
			if baseline and count == 0:
				continue
			var renderer: Object = Overlay.new()
			if baseline and FileAccess.file_exists("res://.godot/fb24_d_baseline/overlay.gd"):
				renderer = load("res://.godot/fb24_d_baseline/overlay.gd").new()
			var catalog := Catalog.new()
			var runtime := RewardFixtures.CaptureRuntimeState.new()
			if count == 0:
				runtime.runtime_skill_levels.clear()
			var registry := RewardFixtures.CaptureRegistry.new()
			registry.instances = {"tower_ascent_flow_owner":RewardFixtures.CaptureFlowOwner.new(), "runtime_perk_state":runtime, "runtime_perk_catalog":catalog, "runtime_perk_overlay_renderer":renderer, "runtime_perk_icon_renderer":Icons.new()}
			var choices: Array[Dictionary] = []
			for id in ["common_bulk_up","common_swiftness","megingjord","common_bulk_up"]:
				var choice: Dictionary = catalog.get_perk_data(id).duplicate(true)
				choice.merge({"reward_pick_kind":"mugong","reward_pick_cost":2,"reward_pick_currency":"muhon"},true)
				choices.append(choice)
			var builder := RewardFixtures.CaptureOfferBuilder.new()
			builder.offer = {"accepted":true,"boss_slot_id":"floor_01_dalji","choices":choices}
			var state := RewardState.new()
			state.set("_offer_builder",builder)
			check(state.start(RewardFixtures.CaptureOwner.new(),registry,Callable()),"D3 production reward entry")
			state.update(1.0)
			var model: Dictionary = state.build_view_model(Vector2(root.size))
			var canvas := RewardCanvas.new()
			canvas.state = state
			root.add_child(canvas)
			canvas.queue_redraw()
			await _capture("d3_%s_%d_of_6" % ["before" if baseline else "after",count])
			if not baseline:
				var receipt: Dictionary = renderer._hwangyeok_unified_button_drawer.get_last_draw_receipt()
				check(receipt.get("route","") == "unified_nine_patch", "D3 continue production route")
				check(renderer._fb24_reward_panel.texture != null,"D3 panel prewarmed by reward entry")
				if count == 2:
					var continue_rect: Rect2 = model.get("continue_rect",Rect2())
					state.reward_hover_mouse_pos = continue_rect.get_center()
					canvas.queue_redraw()
					await _capture("d3_continue_hover")
					var panel: Rect2 = model.get("layout",{}).get("panel_rect",Rect2())
					if not panel.has_area():
						panel = preload("res://scripts/characters/runtime_perk_choice_layout.gd").new().build_layout(Vector2(root.size),4,true)["panel_rect"]
					var slots: Array = []
					for index in range(6):
						var cell: Rect2 = renderer._get_status_slot_rect(panel,index,6)
						check(panel.encloses(Sockets.reward_rect(cell)),"R2 socket contained %d"%index)
						slots.append(str(cell))
					state.reward_hover_mouse_pos = renderer._get_status_slot_rect(panel,0,6).get_center()
					canvas.queue_redraw()
					await _capture("rev1_reward_selected")
					evidence.append({"case":"R2_slots","panel":str(panel),"slots":slots})
			canvas.queue_free()
			state.reset()
			await process_frame

func _button_reverse() -> void:
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string("res://scripts/ui/hwangyeok_unified_button_drawer.gd").replace("hwangyeok_unified_button_primary_idle_v1.png","fb24_intentionally_missing.png")
	check(script.reload() == OK,"D3 typo fixture compiles")
	var bad: Object = script.new()
	bad.prewarm_assets()
	var node := ButtonCanvas.new()
	node.drawer = bad
	root.add_child(node)
	for i in range(4):
		await process_frame
	check(node.receipt.get("route","") == "procedural_fallback","D3 RED typo triggers actual fallback")
	print("D3_REVERSE_TEXTURE_TYPO: RED detected route=" + str(node.receipt.get("route","")))
	node.queue_free()
	await process_frame

func _socket_seals() -> void:
	Sockets.owned = null
	Sockets.reward = null
	Overlay.new().prewarm_traditional_choice_assets()
	check(Sockets.owned != null and Sockets.reward != null,"R2 production prewarm both sockets")
	var boot_source := FileAccess.get_file_as_string("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
	var common_step := boot_source.get_slice("\n\t\t11:\n", 1).get_slice("\n\t\t12:", 0)
	check(common_step.contains("Fb24Sockets.prewarm_step()") and common_step.contains("Tray.prewarm_step()"), "R4 common step 11 prewarm owner wired")
	var probe := SocketProbe.new()
	check(Sockets.draw_owned(probe,Rect2(0,0,85,85),Color.WHITE,false),"R2 owned texture route")
	check(Sockets.draw_reward(probe,Rect2(0,0,96,119)),"R2 reward texture route")
	check(probe.textures == 2,"R2 actual texture calls")
	# Icon fills the ring's measured inner disc (0.805 x width, centre 0.459 y):
	# at the production 96x119 cell the icon must be at least 74px wide and its
	# centre must sit on the ring centre, not the cell centre (user report 09-11).
	var socket_cell := Rect2(0, 0, 96, 119.04)
	var socket_rect := Sockets.reward_rect(socket_cell)
	var icon := Sockets.icon_rect(socket_cell)
	check(icon.size.x >= socket_rect.size.x * 0.76 and icon.size.x <= socket_rect.size.x * 0.805,"R2 icon fills ring inner disc (%.1f of %.1f)" % [icon.size.x, socket_rect.size.x])
	check(absf(icon.get_center().y - (socket_rect.position.y + socket_rect.size.y * 0.459)) <= 0.5,"R2 icon centred on ring centre")
	var script := GDScript.new()
	script.source_code = FileAccess.get_file_as_string("res://scripts/ui/fb24_socket_drawer.gd").replace("owned_mugong_socket_imagegen_v1.png","missing_owned_rev1.png").replace("reward_upgrade_socket_imagegen_v1.png","missing_reward_rev1.png")
	check(script.reload() == OK,"R2 typo copy compiles")
	var bad: Object = script.new()
	bad.prewarm()
	check(not bad.draw_owned(probe,Rect2(0,0,85,85),Color.WHITE,false),"R2 RED owned typo")
	check(not bad.draw_reward(probe,Rect2(0,0,96,119)),"R2 RED reward typo")
	print("R2_REVERSE_SOCKET_PATH: RED detected both paths")
	var strip_source := FileAccess.get_file_as_string("res://scripts/hud/runtime_perk_hud_strip_renderer.gd")
	check(not strip_source.contains("draw_rect("),"R2 strip has no rectangle outlines")
	var source := FileAccess.get_file_as_string("res://scripts/hud/runtime_perk_reward_upgrade_renderer.gd")
	var status_source := FileAccess.get_file_as_string("res://scripts/hud/runtime_perk_status_panel_renderer.gd")
	for method in ["_draw_tower_reward_upgrade_current_highlight","_draw_tower_reward_landing_preview","_draw_tower_reward_material_preview"]:
		var method_source := source if method == "_draw_tower_reward_upgrade_current_highlight" else status_source
		var body := method_source.get_slice("func " + method + "(",1).get_slice("\nfunc ",0)
		check(not body.contains("draw_rect("),"R2 no square highlight " + method)
