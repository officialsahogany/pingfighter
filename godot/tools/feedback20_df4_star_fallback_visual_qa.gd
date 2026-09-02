extends SceneTree

# Real-window Vulkan evidence for the legacy-save migration. The production
# profile formula and production TAB presenter both participate in this frame.

const CharacterInfoOverlayLingpetPresenter := preload(
	"res://scripts/hud/character_info_overlay_lingpet_presenter.gd"
)
const CharacterInfoOverlayValueUtils := preload(
	"res://scripts/hud/character_info_overlay_value_utils.gd"
)
const LingpetCurrentProfile := preload("res://scripts/lingpet/lingpet_current_profile.gd")
const LingpetGuardianStarPresentation := preload(
	"res://scripts/lingpet/lingpet_guardian_star_presentation.gd"
)
const LingpetHatchStatRollState := preload(
	"res://scripts/lingpet/lingpet_hatch_stat_roll_state.gd"
)
const FONT: Font = preload("res://assets/fonts/NanumSquareB.ttf")

const VIEW_SIZE := Vector2i(1264, 964)
const OUTPUT_PATH := "res://docs/qa/feedback20_df4_star_rating_fallback/orosha_legacy_missing_star_migrated_tab.png"
const PET_ID := "orosha"
const LEGACY_DURATION := 41.0


class DictionaryOwner:
	extends RefCounted

	var fields: Dictionary = {}

	func _init(initial: Dictionary) -> void:
		fields = initial.duplicate(true)

	func _get(property: StringName) -> Variant:
		return fields.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		fields[str(property)] = value
		return true


class CaptureCanvas:
	extends Node2D

	var snapshot: Dictionary = {}
	var evidence_text := ""

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.018, 0.035, 0.062), true)
		draw_rect(Rect2(74.0, 42.0, 1116.0, 86.0), Color(0.035, 0.11, 0.105, 0.98), true)
		draw_rect(Rect2(74.0, 42.0, 1116.0, 86.0), Color(0.72, 0.89, 0.58, 0.92), false, 2.0)
		draw_string(FONT, Vector2(104.0, 78.0), "기존 저장 수호령 별점 복구", HORIZONTAL_ALIGNMENT_LEFT, -1.0, 25, Color(0.92, 1.0, 0.88))
		draw_string(FONT, Vector2(104.0, 108.0), evidence_text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 18, Color(1.0, 0.88, 0.52))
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
		push_error("feedback20_df4_star_fallback_visual_qa requires a real window")
		quit(1)
		return
	if RenderingServer.get_rendering_device() == null:
		push_error("feedback20_df4_star_fallback_visual_qa requires Vulkan")
		quit(1)
		return

	var profile := _build_legacy_profile()
	var state := LingpetHatchStatRollState.new()
	state.set_hatch_stat_roll(PET_ID, 0.0, 0.0)
	state.set_guardian_offer_profile(PET_ID, _legacy_stats())
	var before := state.get_guardian_offer_profile(PET_ID)
	if int(before.get("guardian_star_rating", 0)) != 0:
		push_error("visual fixture must begin without a saved star")
		quit(1)
		return
	var computed := LingpetGuardianStarPresentation.compute_from_profile(profile, LEGACY_DURATION)
	var migration: Dictionary = state.ensure_guardian_rating(PET_ID, profile, LEGACY_DURATION)
	var stored := state.get_guardian_offer_profile(PET_ID)
	var score := float(stored.get("guardian_quality_score", -1.0))
	var star := int(stored.get("guardian_star_rating", 0))
	if (
		not bool(migration.get("accepted", false))
		or star < 3
		or star != int(computed.get("guardian_star_rating", 0))
		or not is_equal_approx(score, float(computed.get("guardian_quality_score", -2.0)))
	):
		push_error("missing-star visual fixture did not migrate through the production formula")
		quit(1)
		return

	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := CaptureCanvas.new()
	canvas.snapshot = _build_tab_snapshot(profile, score, star)
	canvas.evidence_text = "저장 별점 0 · 액티브 Lv.3 · 패시브 Lv.3 → 공통 공식 %.4f → %s (1회 기록)" % [
		score,
		LingpetGuardianStarPresentation.star_text(star),
	]
	viewport.add_child(canvas)

	await process_frame
	await RenderingServer.frame_post_draw
	await process_frame
	await RenderingServer.frame_post_draw
	var image: Image = viewport.get_texture().get_image()
	var absolute_output := ProjectSettings.globalize_path(OUTPUT_PATH)
	if DirAccess.make_dir_recursive_absolute(absolute_output.get_base_dir()) != OK:
		push_error("failed to create Feedback 20 DF-4 capture directory")
		quit(1)
		return
	if image == null or image.is_empty() or image.save_png(absolute_output) != OK:
		push_error("failed to save Feedback 20 DF-4 capture")
		quit(1)
		return
	if _count_non_background_pixels(image) < 12000:
		push_error("Feedback 20 DF-4 capture did not traverse visible production drawing")
		quit(1)
		return
	print("feedback20_df4_star_fallback_visual_qa: MISSING_STAR=0 SCORE=%.4f STAR=%d PERSISTED=%d" % [score, star, int(state.get_guardian_offer_profile(PET_ID).get("guardian_star_rating", 0))])
	print("feedback20_df4_star_fallback_visual_qa: DISPLAY=%s RENDERER=%s CAPTURE=orosha_legacy_missing_star_migrated_tab.png" % [DisplayServer.get_name(), RenderingServer.get_current_rendering_method()])
	print("feedback20_df4_star_fallback_visual_qa: ok")
	quit(0)


func _build_legacy_profile() -> Object:
	var profile := LingpetCurrentProfile.new()
	profile.set_pet_id(PET_ID)
	profile.set_loadout("orosha_star_coil", "lingpet_tailwind_steps", 3, 3)
	profile.set_guardian_offer_profile(_legacy_stats())
	return profile


func _build_tab_snapshot(profile: Object, score: float, star: int) -> Dictionary:
	var owner := DictionaryOwner.new({
		"lingpet_id": PET_ID,
		"active_lingpet_id": PET_ID,
		"lingpet_state": "companion",
		"lingpet_slots": [PET_ID, "", ""],
		"lingpet_slot_pet_ids": [PET_ID, "", ""],
		"lingpet_active_slot_index": 0,
		"lingpet_guardian_quality_score": score,
		"lingpet_guardian_star_rating": star,
		"lingpet_active_skill_id": "orosha_star_coil",
		"lingpet_active_skill_level": 3,
		"lingpet_passive_skill_id": "lingpet_tailwind_steps",
		"lingpet_passive_skill_level": 3,
		"lingpet_companion_patrol_speed_default": profile.get_stat("patrol_speed_default", 120.0),
		"lingpet_companion_patrol_speed_min": profile.get_stat("patrol_speed_min", 120.0),
		"lingpet_companion_patrol_speed_max": profile.get_stat("patrol_speed_max", 120.0),
		"lingpet_companion_hit_gauge_gain": profile.get_stat("hit_gauge_gain", 40.0),
		"lingpet_companion_defense_rate": profile.get_stat("defense_rate", 0.0),
		"lingpet_companion_appearance_rate": profile.get_stat("appearance_rate", 0.0),
		"lingpet_duration_pool_pct": 100,
	})
	var snapshot := CharacterInfoOverlayLingpetPresenter.build_panel_snapshot(
		owner,
		Callable(CharacterInfoOverlayValueUtils, "safe_owner_get"),
		3
	)
	snapshot["duration_pool"] = LEGACY_DURATION
	snapshot["duration_pool_max"] = LEGACY_DURATION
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
	if not str(snapshot.get("title", "")).contains(LingpetGuardianStarPresentation.star_text(star)):
		push_error("production TAB title does not contain the migrated star glyphs")
	return snapshot


static func _legacy_stats() -> Dictionary:
	return {
		"patrol_speed_default": 500.0,
		"patrol_speed_min": 440.0,
		"patrol_speed_max": 500.0,
		"hit_gauge_gain": 120.0,
		"defense_or_appearance": 0.16,
		"defense_rate": 0.16,
		"appearance_rate": 0.0,
		"duration_pool_max": LEGACY_DURATION,
	}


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
