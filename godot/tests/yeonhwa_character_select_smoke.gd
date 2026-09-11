extends SceneTree

const Data := preload("res://scripts/ui/character_select_data.gd")
const YeonhwaData := preload("res://scripts/ui/character_select_yeonhwa_data.gd")
const Layout := preload("res://scripts/ui/character_select_layout.gd")
const Motion := preload("res://scripts/ui/character_select_motion_config_builder.gd")
const Prewarm := preload("res://scripts/ui/character_select_prewarm.gd")
const Languages := preload("res://scripts/core/language_settings_data.gd")
const Portraits := preload("res://scripts/characters/player_character_portrait_catalog.gd")

class RecordingScreen extends "res://scripts/ui/character_select_screen.gd":
	var stored_count := 0
	func _store_selection(_character: Dictionary) -> void:
		stored_count += 1

var failures: Array[String] = []
var confirmation_count := 0


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var roster := Data.get_characters()
	var index := -1
	var ids: Array[String] = []
	for i in range(roster.size()):
		var id := str(roster[i].get("id", ""))
		_expect(not ids.has(id), "roster IDs must remain unique")
		ids.append(id)
		if id == "yeonhwa":
			index = i
	_expect(index >= 0, "production roster must contain Yeonhwa")
	if index < 0:
		_finish()
		return
	var yeonhwa: Dictionary = roster[index]
	if OS.get_environment("YEONHWA_QA_RED_PROFILE") == "1":
		yeonhwa = yeonhwa.duplicate(true)
		yeonhwa.erase("lore_affiliation")
	_expect(yeonhwa.get("character_name") == "연화", "approved Korean name")
	_expect(yeonhwa.get("runtime_id") == "yeonhwa", "no alias to another fighter")
	_expect(bool(yeonhwa.get("unlocked", false)), "portrait must be selectable")
	_expect(bool(yeonhwa.get("preview_only", false)), "combat remains unavailable")
	_expect(bool(yeonhwa.get("live2d_trim_transparent_source", false)), "idle uses the authored trim instead of transparent padding")
	_expect(str(yeonhwa.get("portrait_path", "")).contains("_v6_"), "portrait uses the v6 edge repair of the approved motions")
	_expect(Portraits.PORTRAIT_SPECS["yeonhwa"]["path"] == yeonhwa.get("portrait_path"), "shared portrait catalog and select use the same artwork")
	_expect(Layout.full_body_microstat_rows(yeonhwa).size() == 3, "right rail has height, weight and affiliation")
	for map in [Languages.CHARACTER_EN, Languages.CHARACTER_ZH, Languages.CHARACTER_JA, Languages.CHARACTER_ES, Languages.CHARACTER_PT_BR, Languages.CHARACTER_RU]:
		_expect(map.has("yeonhwa"), "each character language map contains Yeonhwa")
		_expect(not str(map.get("yeonhwa", {}).get("lore_affiliation", "")).is_empty(), "affiliation is localized")
	var warm := Prewarm.new()
	warm._add_character_select_assets()
	var warm_paths: Array[String] = []
	for job in warm.jobs:
		warm_paths.append(str(job.get("path", "")))
	if OS.get_environment("YEONHWA_QA_RED_FULLBODY") == "1":
		yeonhwa = yeonhwa.duplicate(true)
		yeonhwa.erase("full_body_live2d_pages")
	var full_body_pages: Array = yeonhwa.get("full_body_live2d_pages", [])
	_expect(full_body_pages.size() == 4, "right rail full-body pages cannot fall back to a placeholder")
	var full_body_count := 0
	for page in full_body_pages:
		var full_body_path := str(page.get("path", ""))
		full_body_count += int(page.get("count", 0))
		_expect(full_body_path.contains("yeonhwa_fullbody_55_idle_v1"), "right rail uses the 5.5-head full-body source")
		_expect(ResourceLoader.exists(full_body_path, "Texture2D"), "full-body page import exists")
		_expect(warm_paths.has(full_body_path), "full-body page is prewarmed")
	_expect(full_body_count == 97, "full-body page cells total 97")
	_expect(is_equal_approx(float(yeonhwa.get("full_body_live2d_interval", 0.0)), 0.021), "right rail follows the established playback cadence")
	var configs: Array = [yeonhwa["live2d_fullframe_sheet_candidates"][0], Motion.build_preview_click_motion_config(yeonhwa), Motion.build_preview_chest_click_motion_config(yeonhwa)]
	for config in configs.slice(1):
		_expect(bool(config.get("trim_transparent_source", false)), "reactions use the same authored trim")
		_expect(float(config.get("min_duration", 0.0)) <= 97.0 * 0.021 + 0.0001, "reaction cannot hold its final frame until the old four-second deadline")
	for config in configs:
		_expect(config.get("count") == 97, "all motions contain 97 frames")
		_expect(is_equal_approx(float(config.get("interval", 0.0)), 0.021), "all motions match the established 97-frame / 2.037-second cadence")
		_expect(config.get("trim_rect") == YeonhwaData.TRIM, "fixed framing for all motions")
		var pages: Array = config.get("pages", [])
		_expect(pages.size() == 4, "four pages per motion")
		var count := 0
		for page in pages:
			var path := str(page.get("path", ""))
			_expect(path.contains("_v6_"), "every animation page belongs to the v6 edge repair set")
			count += int(page.get("count", 0))
			_expect(FileAccess.file_exists(path), "source page exists: " + path)
			_expect(ResourceLoader.exists(path, "Texture2D"), "page import exists: " + path)
			_expect(warm_paths.has(path), "production prewarmer includes: " + path)
		_expect(count == 97, "page cells total 97")
	var screen := RecordingScreen.new()
	screen.auto_start_battle = false
	screen.characters = roster.duplicate(true)
	screen._refresh_visible_indices()
	screen._prepare_hover_state()
	screen._select_index(index)
	_expect(screen.selected_index == index, "production selection can visit Yeonhwa")
	screen.character_confirmed.connect(func(_id: String, _runtime_id: String) -> void: confirmation_count += 1)
	if OS.get_environment("YEONHWA_QA_RED_CONFIRM_GUARD") == "1":
		screen.characters[index]["preview_only"] = false
	screen._confirm_selection()
	_expect(confirmation_count == 0 and screen.stored_count == 0, "preview confirm cannot emit or persist a combat selection")
	_expect(not screen._battle_scene_transition_started and not screen._confirm_intro_state.active, "preview confirm cannot start a transition")
	# Reverse leg exercises the same production method with a playable roster entry.
	screen._select_index(0)
	screen._confirm_selection()
	_expect(confirmation_count == 1 and screen.stored_count == 1, "existing playable confirmation remains live")
	var scales: Array = []
	var lifts: Array = []
	for _i in roster.size():
		scales.append(1.0)
		lifts.append(0.0)
	for view in [Vector2(1920, 1080), Vector2(1280, 720)]:
		var cards := Layout.layout_cards(view, screen.visible_indices, scales, lifts)
		_expect(cards.size() == roster.size(), "every roster card gets a rectangle")
		for i in range(roster.size() - 1):
			_expect(not (cards[i] as Rect2).intersects(cards[i + 1]), "six-card layout cannot overlap")
	screen.free()
	_finish()


func _expect(value: bool, message: String) -> void:
	if not value:
		failures.append(message)


func _finish() -> void:
	for failure in failures:
		push_error(failure)
	print("yeonhwa_character_select_smoke: ", "ok" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)
