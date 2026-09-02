extends SceneTree

# Real-window Vulkan evidence for the same Guardian before and after production
# second-slot fusion plus active/passive rank growth. The production rating
# cache owner and production TAB presenter both participate in both frames.

const CharacterInfoOverlayLingpetPresenter := preload(
	"res://scripts/hud/character_info_overlay_lingpet_presenter.gd"
)
const CharacterInfoOverlayValueUtils := preload(
	"res://scripts/hud/character_info_overlay_value_utils.gd"
)
const LingpetEggRuntime := preload("res://scripts/lingpet/lingpet_egg_runtime.gd")
const LingpetGuardianRunState := preload("res://scripts/lingpet/lingpet_guardian_run_state.gd")
const LingpetGuardianStarPresentation := preload(
	"res://scripts/lingpet/lingpet_guardian_star_presentation.gd"
)
const FONT: Font = preload("res://assets/fonts/NanumSquareB.ttf")

const VIEW_SIZE := Vector2i(1264, 964)
const OUTPUT_DIRECTORY := "res://docs/qa/feedback20_df4_star_rating_live_recalc"
const BEFORE_PATH := OUTPUT_DIRECTORY + "/guardian_star_before_tab.png"
const AFTER_PATH := OUTPUT_DIRECTORY + "/guardian_star_after_tab.png"
const PET_ID := "maribo"
const PRICE_GOLD := 830
const DURATION_MAX := 200.0


class DictionaryOwner:
	extends RefCounted

	var fields := {
		"ai_mode": "champion",
		"lingpet_owned_pet_ids": [PET_ID],
		"owned_lingpet_ids": [PET_ID],
		"owned_ringpet_ids": [PET_ID],
		"lingpet_collection": {PET_ID: true},
		"ringpet_collection": {PET_ID: true},
		"owned_lingpets": {PET_ID: true},
		"owned_ringpets": {PET_ID: true},
		"lingpet_slots": [PET_ID, "", ""],
		"ringpet_slots": [PET_ID, "", ""],
		"lingpet_slot_pet_ids": [PET_ID, "", ""],
		"ringpet_slot_pet_ids": [PET_ID, "", ""],
		"lingpet_active_slot_index": 0,
		"ringpet_active_slot_index": 0,
	}

	func _get(property: StringName) -> Variant:
		return fields.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		fields[str(property)] = value
		return true


class CaptureCanvas:
	extends Node2D

	var snapshot: Dictionary = {}
	var banner := ""
	var accent := Color(0.42, 0.84, 1.0)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.018, 0.035, 0.062), true)
		draw_rect(Rect2(74.0, 42.0, 1116.0, 86.0), Color(0.035, 0.11, 0.105, 0.98), true)
		draw_rect(Rect2(74.0, 42.0, 1116.0, 86.0), accent, false, 2.0)
		draw_string(FONT, Vector2(104.0, 78.0), "GUARDIAN LIVE STAR CACHE", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 25, Color(0.92, 1.0, 0.88))
		draw_string(FONT, Vector2(104.0, 108.0), banner, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(1.0, 0.88, 0.52))
		CharacterInfoOverlayLingpetPresenter.draw_panel(
			self,
			FONT,
			Rect2(286.0, 152.0, 692.0, 760.0),
			snapshot,
			Vector2(-1000.0, -1000.0),
			{},
			[],
			[],
			[],
			[],
			{},
			{},
			null,
			Color(0.055, 0.085, 0.13, 0.98),
			Color(0.28, 0.62, 0.76, 0.80),
			Color(0.035, 0.055, 0.09, 0.96),
			Color(0.50, 0.96, 0.76),
			Color(0.48, 0.56, 0.66),
			Color(0.42, 0.84, 1.0),
			Color(1.0, 0.78, 0.34),
			Color(0.68, 0.76, 0.84),
			Color(0.075, 0.11, 0.16),
			32,
			1.18,
			Callable(),
			3,
			0.0
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		push_error("feedback20_df4_star_live_recalc_visual_qa requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("feedback20_df4_star_live_recalc_visual_qa requires Vulkan")
		quit(1)
		return

	var runtime := _build_runtime_fixture()
	var owner := DictionaryOwner.new()
	runtime._sync_owner(owner)
	var before_profile: Dictionary = runtime._hatch_stat_roll_state.get_guardian_offer_profile(PET_ID)
	var before_score := float(before_profile.get("guardian_quality_score", -1.0))
	var before_star := int(before_profile.get("guardian_star_rating", 0))
	if before_star < 1 or before_star > 2 or int(before_profile.get("guardian_price_gold", -1)) != PRICE_GOLD:
		push_error("before fixture must be a one/two-star Guardian with its creation price")
		quit(1)
		return
	var before_snapshot := _build_tab_snapshot(owner, before_star)
	var before_image: Image = await _capture(
		before_snapshot,
		"BEFORE  active Lv.1 / passive Lv.1  |  score %.4f  |  %d stars  |  price %d" % [before_score, before_star, PRICE_GOLD],
		Color(0.42, 0.84, 1.0),
		BEFORE_PATH
	)
	if before_image == null:
		quit(1)
		return

	var fusion: Dictionary = runtime.apply_guardian_enhancement_candidate(
		{"type": LingpetGuardianRunState.REWARD_TYPE_SECOND_ACTIVE_UNLOCK}, owner, null, PET_ID
	)
	if not bool(fusion.get("accepted", false)):
		push_error("visual fixture could not apply production second-slot fusion")
		quit(1)
		return
	for reward_type in [
		LingpetGuardianRunState.REWARD_TYPE_ACTIVE_SKILL,
		LingpetGuardianRunState.REWARD_TYPE_ACTIVE_SKILL,
		LingpetGuardianRunState.REWARD_TYPE_PASSIVE_SKILL,
		LingpetGuardianRunState.REWARD_TYPE_PASSIVE_SKILL,
	]:
		var result: Dictionary = runtime.apply_guardian_enhancement_candidate(
			{"type": reward_type, "skill_slot": 1}, owner, null, PET_ID
		)
		if not bool(result.get("accepted", false)):
			push_error("visual fixture could not apply production rank growth")
			quit(1)
			return
	runtime._sync_owner(owner)
	var after_profile: Dictionary = runtime._hatch_stat_roll_state.get_guardian_offer_profile(PET_ID)
	var after_score := float(after_profile.get("guardian_quality_score", -1.0))
	var after_star := int(after_profile.get("guardian_star_rating", 0))
	var formula := LingpetGuardianStarPresentation.compute_from_profile(
		runtime._current_profile,
		runtime.get_duration_pool_max()
	)
	if (
		after_star < 3
		or after_star <= before_star
		or after_star != int(formula.get("guardian_star_rating", 0))
		or not is_equal_approx(after_score, float(formula.get("guardian_quality_score", -2.0)))
		or int(after_profile.get("guardian_price_gold", -1)) != PRICE_GOLD
	):
		push_error("after fixture did not persist the production formula or fixed price")
		quit(1)
		return
	var after_snapshot := _build_tab_snapshot(owner, after_star)
	var after_image: Image = await _capture(
		after_snapshot,
		"AFTER  fusion + active Lv.3 / passive Lv.3  |  score %.4f  |  %d stars  |  price %d FIXED" % [after_score, after_star, PRICE_GOLD],
		Color(0.76, 0.94, 0.50),
		AFTER_PATH
	)
	if after_image == null:
		quit(1)
		return
	if hash(before_image.get_data()) == hash(after_image.get_data()):
		push_error("before and after captures must be distinct rendered frames")
		quit(1)
		return
	print("feedback20_df4_star_live_recalc_visual_qa: BEFORE_STAR=%d AFTER_STAR=%d PRICE_BEFORE=%d PRICE_AFTER=%d" % [before_star, after_star, PRICE_GOLD, int(after_profile.get("guardian_price_gold", -1))])
	print("feedback20_df4_star_live_recalc_visual_qa: DISPLAY=%s RENDERER=%s CAPTURES=guardian_star_before_tab.png+guardian_star_after_tab.png" % [DisplayServer.get_name(), RenderingServer.get_current_rendering_method()])
	print("feedback20_df4_star_live_recalc_visual_qa: ok")
	quit(0)


func _capture(snapshot: Dictionary, banner: String, accent: Color, output_path: String) -> Image:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.snapshot = snapshot
	canvas.banner = banner
	canvas.accent = accent
	viewport.add_child(canvas)
	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var absolute_output := ProjectSettings.globalize_path(output_path)
	if DirAccess.make_dir_recursive_absolute(absolute_output.get_base_dir()) != OK:
		push_error("failed to create live-star capture directory")
		return null
	if image == null or image.is_empty() or image.save_png(absolute_output) != OK:
		push_error("failed to save live-star capture: %s" % output_path)
		return null
	if _count_non_background_pixels(image) < 12000:
		push_error("capture did not traverse visible production TAB drawing: %s" % output_path)
		return null
	viewport.queue_free()
	await process_frame
	return image


func _build_runtime_fixture() -> Object:
	var runtime := LingpetEggRuntime.new()
	runtime._state = LingpetEggRuntime.STATE_COMPANION
	runtime._pet_id = PET_ID
	runtime._current_profile.set_pet_id(PET_ID)
	runtime._loadout_state.set_pet_loadout(
		null, PET_ID, "maribo_hydro_sphere", "lingpet_ring_dash", 1, 1
	)
	runtime._current_profile.set_loadout_from_data(runtime._loadout_state.get_loadout(PET_ID))
	runtime._guardian_run_state.set_duration_pool_for_tests(DURATION_MAX, DURATION_MAX)
	runtime._hatch_stat_roll_state.set_hatch_stat_roll(PET_ID, 0.0, 0.0)
	runtime._hatch_stat_roll_state.set_guardian_offer_profile(PET_ID, {
		"patrol_speed_default": 500.0,
		"patrol_speed_min": 440.0,
		"patrol_speed_max": 500.0,
		"hit_gauge_gain": 120.0,
		"defense_or_appearance": 0.15,
		"defense_rate": 0.15,
		"appearance_rate": 0.0,
		"duration_pool_max": DURATION_MAX,
		"guardian_price_gold": PRICE_GOLD,
	})
	runtime._guardian_run_context_coordinator.sync_current_profile(
		PET_ID,
		PET_ID,
		runtime._current_profile,
		runtime._loadout_state,
		runtime._guardian_run_state,
		runtime._loadout_state.get_loadout(PET_ID),
		runtime._hatch_stat_roll_state
	)
	runtime._loadout_state.mark_runtime_cache_applied("visual-rating-fixture")
	return runtime


func _build_tab_snapshot(owner: Object, star: int) -> Dictionary:
	var snapshot := CharacterInfoOverlayLingpetPresenter.build_panel_snapshot(
		owner,
		Callable(CharacterInfoOverlayValueUtils, "safe_owner_get"),
		3
	)
	snapshot["duration_pool"] = DURATION_MAX
	snapshot["duration_pool_max"] = DURATION_MAX
	snapshot["duration_pool_pct"] = 100
	for icon_key in [
		"companion_skill_card_path",
		"companion_skill_card_path_1",
		"companion_skill_icon_path",
		"companion_skill_icon_path_1",
		"companion_passive_skill_icon_path",
		"companion_passive_skill_icon_path_1",
	]:
		snapshot[icon_key] = ""
	if not str(snapshot.get("title", "")).contains(
		LingpetGuardianStarPresentation.star_text(star)
	):
		push_error("production TAB title does not contain the current star glyphs")
	return snapshot


static func _count_non_background_pixels(image: Image) -> int:
	var count := 0
	var background := image.get_pixel(0, 0)
	for y in range(0, image.get_height(), 2):
		for x in range(0, image.get_width(), 2):
			var pixel := image.get_pixel(x, y)
			var delta := absf(pixel.r - background.r) + absf(pixel.g - background.g) + absf(pixel.b - background.b)
			if delta > 0.10:
				count += 1
	return count
