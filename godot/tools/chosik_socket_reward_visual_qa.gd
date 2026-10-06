extends SceneTree

# 초식 소켓 강화(선풍각 슬라이스) 실창 Vulkan 캡처. 실제 메인 씬을 세린으로 부팅하고, 제품 기둥 HUD 가
# 그리는 프레임에 보상 화면 상태를 승리 전리품 국면에 얹어 battle_scene_drawer 경로 그대로 찍는다(UI-004).
# 기획: docs/chosik_socket_upgrade_design.md §3.3.

const MainScene := preload("res://scenes/main.tscn")
const TowerAscentFeatureFlags := preload("res://scripts/tower_ascent/tower_ascent_feature_flags.gd")
const TowerRewardPickState := preload("res://scripts/tower_ascent/tower_reward_pick_state.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const ChosikSocketCatalog := preload("res://scripts/characters/chosik_socket_catalog.gd")
const ChosikSocketForgeLayout := preload("res://scripts/hud/chosik_socket_forge_layout.gd")

const OUTPUT_DIR := "res://.godot/codex_captures/chosik_socket_reward"
const WINDOW_SIZE := Vector2i(2020, 1246)
# 부팅 프리웜은 프레임마다 시간 예산으로 나눠 돈다. 디스크가 붐비면 프레임 수가 늘어나므로 벽시계로 기다린다.
const BOOT_TIMEOUT_MSEC := 300000
const SKILL := "shadow_step"

var _captures: Array[String] = []
var _output_dir := ""


class ProxyRegistry:
	extends RefCounted

	var base: Object = null
	var overrides: Dictionary = {}

	func get_instance(key: String) -> Variant:
		if overrides.has(key):
			return overrides[key]
		return base.get_instance(key) if base != null and base.has_method("get_instance") else null

	func get_cached_instance(key: String) -> Variant:
		if overrides.has(key):
			return overrides[key]
		if base != null and base.has_method("get_cached_instance"):
			return base.get_cached_instance(key)
		return get_instance(key)


class CaptureFlowOwner:
	extends RefCounted

	var balances := {"muhon": 26, "gold": 0, "chance_gems": 3}

	func get_reward_pick_context() -> Dictionary:
		return {"node_resolution_id": "visual-chosik-socket", "boss_slot_id": "floor_01_dalji"}

	func get_run_state_snapshot() -> Dictionary:
		return balances.duplicate(true)

	func _get_effective_muhon_cost(base_cost: int) -> int:
		return base_cost

	func finalize_reward_pick(_vision_boss_slot_id: String = "") -> Dictionary:
		return {"accepted": true, "applied": true}

	func apply_reward_pick_chosik_socket(
		_skill_id: String,
		_target_tier: int,
		_branch: String,
		cost: int,
		effect_callback: Callable,
		rollback_callback: Callable = Callable()
	) -> Dictionary:
		if int(balances.get("muhon", 0)) < cost:
			return {"accepted": false, "applied": false, "reason": "insufficient_muhon"}
		if not bool(effect_callback.call()):
			if rollback_callback.is_valid():
				rollback_callback.call()
			return {"accepted": false, "applied": false, "reason": "effect_rejected"}
		balances["muhon"] = int(balances.get("muhon", 0)) - cost
		return {"accepted": true, "applied": true}


class CaptureOfferBuilder:
	extends RefCounted

	func build_offer(
		_context: Dictionary,
		_owner: Object,
		_registry: Object,
		_roll_overrides: Dictionary = {},
		_reroll_counter: int = 0
	) -> Dictionary:
		return {
			"accepted": true,
			"boss_slot_id": "floor_01_dalji",
			"offer_generation": 0,
			"choices": [
				{"id": "tower_bag_expansion", "name": "보따리 확장", "reward_pick_kind": "bag_expansion", "reward_pick_cost": 5, "is_instant": true},
				{"id": "common_refresh", "name": "새로고침", "reward_pick_kind": "refresh", "reward_pick_cost": 2, "is_instant": true},
				{"id": "tower_bag_expansion", "name": "보따리 확장", "reward_pick_kind": "bag_expansion", "reward_pick_cost": 40, "is_instant": true},
			],
		}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("chosik socket reward visual QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("chosik socket reward visual QA requires a Vulkan rendering device")
		return
	TowerAscentFeatureFlags.debug_set_vertical_slice_enabled(true)
	LanguageSettings.set_test_locale_override("ko")
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_NO_FOCUS, true)
	DisplayServer.window_set_size(WINDOW_SIZE)
	var tag := "yeomam"
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--branch="):
			tag = argument.trim_prefix("--branch=")
	_output_dir = ProjectSettings.globalize_path(OUTPUT_DIR.path_join(tag))
	if DirAccess.make_dir_recursive_absolute(_output_dir) != OK:
		_fail("could not create capture directory")
		return
	if not _prepare_selection_state():
		_fail("GameSelectionState was unavailable")
		return
	var main_node: Node = MainScene.instantiate()
	get_root().add_child(main_node)
	var boot_frames := 0
	var boot_started := Time.get_ticks_msec()
	while not bool(main_node.call("_is_boot_warmup_finished")) and Time.get_ticks_msec() - boot_started < BOOT_TIMEOUT_MSEC:
		await process_frame
		boot_frames += 1
		if boot_frames % 600 == 0:
			print("[ChosikRewardQA] boot_frames=%d elapsed_sec=%.1f" % [boot_frames, float(Time.get_ticks_msec() - boot_started) / 1000.0])
	if not bool(main_node.call("_is_boot_warmup_finished")):
		_fail("production boot prewarm timed out after %d frames" % boot_frames)
		return
	print("[ChosikRewardQA] boot_ready frames=%d" % boot_frames)
	_prepare_battle_scene(main_node)
	DisplayServer.window_set_size(WINDOW_SIZE)
	for _frame in range(30):
		main_node.queue_redraw()
		await process_frame
	# 탑 흐름을 켜 제품과 같은 윗줄(불씨 띠)을 쓴다. 보상 화면 결제만 캡처용 흐름 소유자로 돌린다.
	var real_flow: Object = _get_module(main_node, "tower_ascent_flow_owner")
	if real_flow != null and real_flow.has_method("prepare_vertical_slice_combat"):
		var prepared := bool(real_flow.prepare_vertical_slice_combat(main_node, {
			"run_id": "chosik-socket-visual-qa",
			"current_stage": 1,
			"map_seed": 2727,
			"run_state": {"muhon": 26, "gold": 0, "chance_gems": 3},
		}))
		print("[ChosikRewardQA] tower_flow_prepared=%s phase=%s" % [
			prepared,
			str(real_flow.get_phase_name()) if real_flow.has_method("get_phase_name") else "?",
		])
	for _frame in range(10):
		main_node.queue_redraw()
		await process_frame
	main_node.set_process(false)
	main_node.set_physics_process(false)
	var registry: Object = main_node.get("gameplay_modules")
	var loot: Object = _get_module(main_node, "victory_loot_phase_state")
	var hover_state: Object = _get_module(main_node, "skill_orb_tooltip_hover_state")
	if registry == null or loot == null or hover_state == null:
		_fail("production modules unavailable (registry/loot/hover)")
		return
	var flow := CaptureFlowOwner.new()
	var proxy := ProxyRegistry.new()
	proxy.base = registry
	proxy.overrides["tower_ascent_flow_owner"] = flow
	var reward_state: Object = TowerRewardPickState.new()
	reward_state.set("_offer_builder", CaptureOfferBuilder.new())
	if not bool(reward_state.start(main_node, proxy, Callable())):
		_fail("reward pick could not start on the production registry")
		return
	loot.set("active", true)
	loot.set("_reward_pick_state", reward_state)
	reward_state.update(1.0)
	var view_size: Vector2 = main_node.get_viewport_rect().size
	var slot := _find_slot(hover_state, main_node, proxy)
	if slot.is_empty():
		_fail("the production hover geometry reported no shadow_step orb")
		return
	var center: Vector2 = slot.get("center", Vector2.ZERO)
	var radius := float(slot.get("radius", 0.0))
	print("[ChosikRewardQA] view=%s orb_center=%s radius=%.1f" % [view_size, center, radius])

	# 00: 입구를 끈 기준선(같은 보상 화면, 초식구슬 자리만 없음).
	proxy.overrides["skill_orb_tooltip_hover_state"] = null
	var baseline := await _capture(main_node, "00_board_entry_off.png")
	proxy.overrides.erase("skill_orb_tooltip_hover_state")
	var entry := await _capture(main_node, "01_board_entry.png")
	_move(reward_state, center, view_size)
	var hovered := await _capture(main_node, "02_board_orb_hover.png")
	_report_orb_pixels("entry_vs_off", baseline, entry, center, radius)
	_report_orb_pixels("hover_vs_entry", entry, hovered, center, radius)

	# 정적 LOD(UI-004): 맥동 없이 같은 빛.
	var previous_max_fps := int(Engine.max_fps)
	Engine.max_fps = BattleRenderQuality.FPS_CAP_LOD_MAX_FPS
	BattleRenderQuality.reset_cache_for_test()
	_move(reward_state, center + Vector2(radius * 8.0, 0.0), view_size)
	var static_lod := await _capture(main_node, "02b_board_entry_static_lod.png")
	_report_orb_pixels("static_lod_vs_off", baseline, static_lod, center, radius)
	Engine.max_fps = previous_max_fps
	BattleRenderQuality.reset_cache_for_test()

	# 03~04: 종파 선택(위 큰 그림 + 아래 설명, 구슬·원판 없음, 사용자 2026-10-06). hover 는 0.16초에 걸쳐 커진다.
	_tap(reward_state, center, view_size)
	_move(reward_state, Vector2(4.0, 4.0), view_size)
	reward_state.update(0.3)
	await _capture(main_node, "03_branch_pick.png")
	var modal := _modal(reward_state, view_size)
	var layout: Dictionary = modal.get("layout", {})
	var rects: Array = layout.get("card_rects", [])
	if rects.size() != 2:
		_fail("branch pick did not lay out two cards")
		return
	var pick_left := OS.get_cmdline_user_args().has("--branch=seomyeong")
	var picked: Rect2 = rects[0] if pick_left else rects[1]
	var other: Rect2 = rects[1] if pick_left else rects[0]
	_move(reward_state, picked.position + picked.size * Vector2(0.5, 0.28), view_size)
	reward_state.update(0.3)
	await _capture(main_node, "03b_branch_hover_art.png")
	Engine.max_fps = BattleRenderQuality.FPS_CAP_LOD_MAX_FPS
	BattleRenderQuality.reset_cache_for_test()
	await _capture(main_node, "03c_branch_static_lod.png")
	Engine.max_fps = previous_max_fps
	BattleRenderQuality.reset_cache_for_test()
	_tap(reward_state, picked.get_center(), view_size)
	_move(reward_state, other.get_center(), view_size)
	reward_state.update(0.3)
	await _capture(main_node, "04_branch_selected_other_hover.png")

	# 05~07: 종파를 고르면 첫 구슬이 차오른다(빛이 흘러옴 → 차오름 → 섬광 → 다 찬 구슬과 다음 구슬).
	_tap(reward_state, (layout.get("confirm_button_rect", Rect2()) as Rect2).get_center(), view_size)
	reward_state.update(0.25)
	await _capture(main_node, "05_fill_comet.png")
	reward_state.update(0.40)
	await _capture(main_node, "06_fill_liquid.png")
	reward_state.update(0.37)
	await _capture(main_node, "06b_fill_flash.png")
	reward_state.update(1.0)
	await _capture(main_node, "07_forge_tier2.png")
	var forge_modal := _modal(reward_state, view_size)
	var forge_value: Variant = (forge_modal.get("chosik_socket", {}) as Dictionary).get("forge", {})
	var forge_layout := ChosikSocketForgeLayout.build(
		(forge_modal.get("layout", {}) as Dictionary).get("card_band_rect", Rect2()),
		(forge_value as Dictionary).get("uvs", []) if forge_value is Dictionary else []
	)
	var bead_centers: Array = forge_layout.get("bead_centers", [])
	if bead_centers.size() != ChosikSocketCatalog.SOCKET_COUNT:
		_fail("the forge did not lay out four orbs")
		return
	_move(reward_state, bead_centers[3], view_size)
	await _capture(main_node, "07b_forge_hover_bead4.png")
	_move(reward_state, Vector2.ZERO, view_size)
	Engine.max_fps = BattleRenderQuality.FPS_CAP_LOD_MAX_FPS
	BattleRenderQuality.reset_cache_for_test()
	await _capture(main_node, "07d_forge_static_lod.png")
	Engine.max_fps = previous_max_fps
	BattleRenderQuality.reset_cache_for_test()

	# 08~10: 5단까지(넷째 구슬은 네 구슬이 함께 빛나는 섬광), 완성 보상.
	flow.balances["muhon"] = 40
	for _tier in range(2):
		_key(reward_state, KEY_ENTER, view_size)
		_key(reward_state, KEY_SPACE, view_size)
	_key(reward_state, KEY_ENTER, view_size)
	reward_state.update(1.05)
	await _capture(main_node, "07c_fill_final_flash.png")
	_key(reward_state, KEY_SPACE, view_size)
	await _capture(main_node, "08_completion_three_cards.png")
	_key(reward_state, KEY_RIGHT, view_size)
	await _capture(main_node, "09_completion_selected.png")
	_key(reward_state, KEY_ENTER, view_size)
	await _capture(main_node, "10_tier5_maxed.png")
	_key(reward_state, KEY_ESCAPE, view_size)
	await _capture(main_node, "11_board_after_tier5.png")
	# 11b: 5단 완성 뒤 구슬 hover 툴팁(효과 줄 + 완성 보상 줄).
	_move(reward_state, center, view_size)
	await _capture(main_node, "11b_board_orb_hover_tier5.png")
	_move(reward_state, center + Vector2(radius * 8.0, 0.0), view_size)

	# 12: 전투 HUD 구슬 색(보상 화면을 닫은 전투 프레임).
	loot.set("active", false)
	await _capture(main_node, "12_battle_hud_tint.png")

	# 13~16: 전투 초식구슬 툴팁(제품 툴팁 드라이버 → 오버레이 호스트 → 툴팁 렌더러). 게임패드 툴팁 선택으로 띄운다.
	var perk_state: Object = registry.get_instance("runtime_perk_state")
	var socket_state: Object = perk_state.get_chosik_socket_state()
	var tag_branch := str(socket_state.get_branch(SKILL))
	var saved_sockets: Dictionary = socket_state.export_state()
	if not await _show_battle_tooltip(main_node, registry, hover_state):
		_fail("the production tooltip driver did not select the shadow_step orb")
		return
	await _capture_battle_tooltip(main_node, registry, "13_battle_tooltip_tier5.png")
	for tier in [2, 3]:
		socket_state.restore_state({"version": 1, "records": {SKILL: {"tier": tier, "branch": tag_branch, "completion": {}}}})
		perk_state.notify_chosik_socket_changed(main_node, registry)
		await _capture_battle_tooltip(main_node, registry, "%d_battle_tooltip_tier%d.png" % [12 + tier, tier])
	LanguageSettings.set_test_locale_override("en")
	await _capture_battle_tooltip(main_node, registry, "16_battle_tooltip_tier3_en.png")
	LanguageSettings.set_test_locale_override("ko")
	socket_state.restore_state(saved_sockets)
	perk_state.notify_chosik_socket_changed(main_node, registry)
	var tooltip_driver: Object = _get_module(main_node, "battle_scene_skill_tooltip_driver")
	if tooltip_driver != null:
		tooltip_driver.hide_tooltip_overlay(registry)

	var chosik_state: Object = registry.get_instance("runtime_perk_state").get_chosik_socket_state()
	print("[ChosikRewardQA] final tier=%d branch=%s completion=%s" % [
		int(chosik_state.get_tier(SKILL)),
		str(chosik_state.get_branch(SKILL)),
		str(chosik_state.get_completion(SKILL)),
	])
	print("[ChosikRewardQA] captures=%d evidence=%s" % [_captures.size(), _output_dir])
	print("chosik_socket_reward_visual_qa: ok")
	reward_state.reset()
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	LanguageSettings.set_test_locale_override("")
	var recorder: Object = _get_module(main_node, "victory_highlight_recorder")
	if recorder != null and recorder.has_method("release_match_clips"):
		recorder.release_match_clips()
	await process_frame
	var gameplay_modules: Object = main_node.get("gameplay_modules")
	if gameplay_modules != null and gameplay_modules.has_method("clear_all"):
		gameplay_modules.clear_all()
	main_node.set_script(null)
	main_node.queue_free()
	for _frame in range(3):
		await process_frame
	quit(0)


func _capture(main_node: Node, file_name: String) -> Image:
	for _frame in range(6):
		main_node.queue_redraw()
		await process_frame
	await RenderingServer.frame_post_draw
	var image := get_root().get_texture().get_image()
	if image == null or image.is_empty():
		_fail("empty capture: %s" % file_name)
		return null
	var path := _output_dir.path_join(file_name)
	if image.save_png(path) != OK:
		_fail("could not save capture: %s" % path)
		return null
	_captures.append(path)
	print("[ChosikRewardQA] %s size=%s" % [path, image.get_size()])
	return image


# 게임패드 툴팁 순환(제품 입력 경로와 같은 드라이버)으로 선풍각 구슬을 고른다.
func _show_battle_tooltip(main_node: Node, registry: Object, hover_state: Object) -> bool:
	var driver: Object = _get_module(main_node, "battle_scene_skill_tooltip_driver")
	if driver == null:
		return false
	for _attempt in range(8):
		driver.cycle_gamepad_tooltip(main_node, registry)
		if str(hover_state.get_gamepad_selected_skill_name()) == SKILL:
			return true
	return false


# 오버레이 호스트는 부를 때마다 등장 진행도(0.14초)를 갱신하므로, 한 번 부르고 기다린 뒤 다시 불러 다 떠오른 툴팁을 찍는다.
func _capture_battle_tooltip(main_node: Node, registry: Object, file_name: String) -> void:
	var driver: Object = _get_module(main_node, "battle_scene_skill_tooltip_driver")
	driver.queue_tooltip_overlay_redraw(main_node, registry)
	await create_timer(0.25).timeout
	driver.queue_tooltip_overlay_redraw(main_node, registry)
	await _capture(main_node, file_name)
	var tooltip_renderer: Object = registry.get_instance("smasher_skill_orb_tooltip_renderer")
	var receipt: Dictionary = tooltip_renderer.get_last_chosik_socket_receipt() if tooltip_renderer != null else {}
	print("[ChosikRewardQA] tooltip %s title=%s subtitle=%s lines=%s tooltip_rect=%s box_rect=%s" % [
		file_name,
		str(receipt.get("title_text", "")),
		str(receipt.get("subtitle", "")),
		str(receipt.get("line_texts", [])),
		str(receipt.get("tooltip_rect", Rect2())),
		str(receipt.get("box_rect", Rect2())),
	])


# 구슬 실루엣 안 평균 밝기 차이와, 빛이 닿지 않는 바깥 사각 모서리(반지름 2.9배)의 차이(UI-008).
func _report_orb_pixels(label: String, before: Image, after: Image, center: Vector2, radius: float) -> void:
	if before == null or after == null or before.get_size() != after.get_size():
		print("[ChosikRewardQA] pixels %s unavailable" % label)
		return
	var scale := Vector2(before.get_size()) / Vector2(get_root().get_visible_rect().size)
	var c := center * scale
	var r := radius * scale.x
	var inside_before := 0.0
	var inside_after := 0.0
	var count := 0
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if Vector2(x, y).distance_to(c) > r * 0.9:
				continue
			if x < 0 or y < 0 or x >= before.get_width() or y >= before.get_height():
				continue
			inside_before += before.get_pixel(x, y).get_luminance()
			inside_after += after.get_pixel(x, y).get_luminance()
			count += 1
	var corner_delta := 0.0
	var corner_count := 0
	for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
		var p := c + corner * r * 2.9
		var px := int(p.x)
		var py := int(p.y)
		if px < 0 or py < 0 or px >= before.get_width() or py >= before.get_height():
			continue
		corner_delta += absf(after.get_pixel(px, py).get_luminance() - before.get_pixel(px, py).get_luminance())
		corner_count += 1
	print("[ChosikRewardQA] pixels %s inside_mean_before=%.4f inside_mean_after=%.4f corner_delta=%.4f corners=%d" % [
		label,
		inside_before / maxf(1.0, float(count)),
		inside_after / maxf(1.0, float(count)),
		corner_delta,
		corner_count,
	])


func _find_slot(hover_state: Object, main_node: Node, registry: Object) -> Dictionary:
	var slots: Array = hover_state.get_skill_orb_slots(main_node, registry)
	for slot_value: Variant in slots:
		if slot_value is Dictionary and str((slot_value as Dictionary).get("skill_name", "")) == SKILL:
			return slot_value as Dictionary
	return {}


func _modal(reward_state: Object, view_size: Vector2) -> Dictionary:
	var value: Variant = reward_state.build_view_model(view_size).get("inline_modal", {})
	return value if value is Dictionary else {}


func _move(reward_state: Object, position: Vector2, view_size: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = position
	reward_state.handle_input(event, view_size)


func _tap(reward_state: Object, position: Vector2, view_size: Vector2) -> void:
	for pressed in [true, false]:
		var event := InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = position
		reward_state.handle_input(event, view_size)


func _key(reward_state: Object, keycode: Key, view_size: Vector2) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	reward_state.handle_input(event, view_size)


func _prepare_selection_state() -> bool:
	var selection_state := get_root().get_node_or_null("GameSelectionState")
	if selection_state == null or not selection_state.has_method("set_stage"):
		return false
	if selection_state.has_method("set_character"):
		selection_state.set_character({"id": "viper", "runtime_id": "viper", "name": "세린"})
	selection_state.set_stage(1, "dalji", false, "dalji")
	if selection_state.has_method("set_league_mode"):
		selection_state.set_league_mode("champion")
	if selection_state.has_method("request_skip_battle_logo_once"):
		selection_state.request_skip_battle_logo_once()
	return true


func _prepare_battle_scene(main_node: Node) -> void:
	if main_node.has_method("_initialize_battle"):
		main_node.call("_initialize_battle", false)
	if main_node.has_method("configure_player_character"):
		main_node.call("configure_player_character", "viper")
	var warmup: Object = _get_module(main_node, "battle_boot_warmup_controller")
	if warmup != null:
		warmup.set("boot_warmup_finished", true)
		warmup.set("boot_warmup_step", 999)
	var logo_intro: Object = _get_module(main_node, "penguin_logo_intro")
	if logo_intro != null:
		logo_intro.set("active", false)
	var flow: Object = _get_module(main_node, "battle_scene_flow_controller")
	if flow != null:
		flow.set("_battle_initialized", true)
		flow.set("_stage_landing_intro_started", true)
		flow.set("_ball_spawn_intro_started", true)
	var landing_intro: Object = _get_module(main_node, "stage_landing_intro")
	if landing_intro != null:
		landing_intro.set("active", false)
	var ball_spawn_intro: Object = _get_module(main_node, "stage_ball_spawn_intro")
	if ball_spawn_intro != null:
		if ball_spawn_intro.has_method("reset"):
			ball_spawn_intro.reset()
		ball_spawn_intro.set("active", false)
		ball_spawn_intro.set("overlay_active", false)
	main_node.set("ball_active", false)
	main_node.set("waiting_for_serve", false)
	main_node.set("boss_pos", Vector2(325.0, 25.0))
	main_node.set("player_pos", Vector2(310.0, 650.0))
	main_node.queue_redraw()


func _get_module(main_node: Node, key: String) -> Object:
	if main_node == null or not main_node.has_method("_get_module"):
		return null
	var value: Variant = main_node.call("_get_module", key)
	if typeof(value) == TYPE_OBJECT and is_instance_valid(value):
		return value as Object
	return null


func _fail(message: String) -> void:
	TowerAscentFeatureFlags.debug_clear_vertical_slice_override()
	LanguageSettings.set_test_locale_override("")
	push_error(message)
	quit(1)
