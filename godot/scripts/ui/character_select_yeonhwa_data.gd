extends RefCounted

## Yeonhwa's presentation-only roster entry. Combat remains unavailable.
const ROOT := "res://assets/ui/character_live2d/yeonhwa/"
const MOTION_VERSION := "v6"
const STILL := ROOT + "yeonhwa_upperbody_idle_" + MOTION_VERSION + "_still.png"
const TRIM := Rect2(110.0, 80.0, 804.0, 824.0)
# Match the established character-select cadence, including reaction return.
const FRAME_INTERVAL := 0.021
const MOTION_DURATION := 97.0 * FRAME_INTERVAL
const FULL_BODY_PREFIX := ROOT + "yeonhwa_fullbody_55_idle_v1"


static func get_character() -> Dictionary:
	var idle := _motion("idle")
	var full_body_pages := _full_body_pages()
	var character: Dictionary = {
		"id": "yeonhwa",
		"runtime_id": "yeonhwa",
		"name": "파계승",
		"character_name": "연화",
		"name_latin": "YEONHWA",
		"class_name": "파계승",
		"role": "준비중",
		"tagline": "삿갓 아래 미소를 감춘 파계승",
		"description": "붉은 머리와 삿갓, 목탁과 염주를 지닌 파계승.",
		"lore_height": "158cm",
		"lore_weight": "47kg",
		"lore_affiliation": "무소속 · 유랑승",
		"unlocked": true,
		"preview_only": true,
		"stats": {},
		"skill_icon_paths": [],
		"card_color": Color8(220, 139, 133),
		"glow_color": Color8(234, 162, 145),
		"portrait_path": STILL,
		"full_body_live2d_path": FULL_BODY_PREFIX + "_still.png",
		"full_body_live2d_sheet_path": full_body_pages[0]["path"],
		"full_body_live2d_pages": full_body_pages,
		"full_body_live2d_cols": 5,
		"full_body_live2d_rows": 5,
		"full_body_live2d_count": 97,
		"full_body_live2d_interval": FRAME_INTERVAL,
		"full_body_live2d_trim_rect": Rect2(307.0, 74.0, 386.0, 784.0),
		# Previous 1.0 fit was floor-clamped to 0.902; reduce that visible size by 12%.
		"full_body_live2d_stage_scale": 0.79376,
		"card_face_focus": Vector2(0.49, 0.30),
		"card_face_source_height_ratio": 0.43,
		"live2d_preview_still_path": STILL,
		"live2d_fullframe_sheet_path": idle["path"],
		"live2d_fullframe_sheet_candidates": [idle],
		"live2d_fullframe_cols": 5,
		"live2d_fullframe_rows": 5,
		"live2d_fullframe_count": 97,
		"live2d_fullframe_interval": FRAME_INTERVAL,
		"live2d_trim_rect": TRIM,
		"live2d_deform_fullframe_sheet": false,
		"live2d_canvas_offsets_enabled": false,
		"live2d_motion_regions_enabled": false,
		"live2d_blink_enabled": false,
		"live2d_float_bob": 0.0,
		"live2d_float_sway": 0.0,
		"live2d_float_scale": 0.0,
		"live2d_mouse_response": 0.0,
		"live2d_stage_scale": 1.0,
		"live2d_stage_y_offset": 0.0,
		"live2d_stage_min_top_ratio": 0.035,
		"live2d_card_cutline_ratio": 0.79,
		"live2d_align_bottom_to_cutline": true,
		"live2d_trim_transparent_source": true,
		"click_motion_voice_disabled": true,
		"chest_click_motion_voice_path": "",
		"chest_click_hit_rect": Rect2(0.29, 0.36, 0.34, 0.22),
	}
	_add_reaction(character, "click_motion", "click")
	_add_reaction(character, "chest_click_motion", "chest")
	return character


static func _full_body_pages() -> Array:
	var pages: Array = []
	for index in range(4):
		pages.append({
			"path": FULL_BODY_PREFIX + "_page%02d.png" % index,
			"cols": 5, "rows": 5,
			"count": 22 if index == 3 else 25,
		})
	return pages


static func _motion(motion: String) -> Dictionary:
	var pages: Array = []
	for index in range(4):
		pages.append({
			"path": ROOT + "yeonhwa_upperbody_%s_%s_page%02d.png" % [motion, MOTION_VERSION, index],
			"cols": 5,
			"rows": 5,
			"count": 22 if index == 3 else 25,
		})
	return {
		"path": pages[0]["path"], "pages": pages,
		"cols": 5, "rows": 5, "count": 97, "interval": FRAME_INTERVAL,
		"trim_rect": TRIM,
	}


static func _add_reaction(character: Dictionary, prefix: String, motion: String) -> void:
	var config := _motion(motion)
	character[prefix + "_sheet_path"] = config["path"]
	for key in ["pages", "cols", "rows", "count", "interval", "trim_rect"]:
		character[prefix + "_" + key] = config[key]
	character[prefix + "_min_interval"] = 0.016
	character[prefix + "_min_duration"] = MOTION_DURATION
	# The sheets share exact neutral endpoints. Two source-over fades darken
	# their overlap, so switch directly to preserve the approved skin/robe values.
	character[prefix + "_transition_duration"] = 0.0
	character[prefix + "_return_transition_duration"] = 0.0
	character[prefix + "_restore_elapsed_mode"] = "restart"
	character[prefix + "_align_bottom_to_cutline"] = true
	character[prefix + "_trim_transparent_source"] = true
	character[prefix + "_float_motion_enabled"] = false
	character[prefix + "_stage_scale"] = 1.0
