extends RefCounted

const ProjectResourceLoader := preload(
	"res://scripts/resources/project_resource_loader.gd"
)

const REMOVED_ROUTE_ENV := "FEEDBACK17_AB1_REMOVE_TRAINING_UI_C01"

const ROLE_BACKGROUND := "background"
const ROLE_CARD_CHROME := "card_chrome"
const ROLE_STAGE_PANEL := "stage_panel"
const ROLE_STATS_PANEL := "stats_panel"
const ROLES := [
	ROLE_BACKGROUND,
	ROLE_CARD_CHROME,
	ROLE_STAGE_PANEL,
	ROLE_STATS_PANEL,
]
# 수련장 C02(도장 무드, 2026-09-21): C01 위에 얹는 선택 역할. 비트맵은 Codex imagegen
# 레인이 착지하고, 없는 동안은 C01 완전 번들만으로 그린다. 선택 역할은 번들 준비
# 판정(is_ready)에 관여하지 않고, 부재는 경고 없이 프리웜 1회에서만 stat 한다(GRT-004).
const ROLE_BACKGROUND_C02 := "background_c02"
const ROLE_STAGE_INTERIOR_C02 := "stage_interior_c02"
const ROLE_TITLE_FLOURISH_C02 := "title_flourish_c02"
const ROLE_TITLE_SEAL_C02 := "title_seal_c02"
const OPTIONAL_ROLES := [
	ROLE_BACKGROUND_C02,
	ROLE_STAGE_INTERIOR_C02,
	ROLE_TITLE_FLOURISH_C02,
	ROLE_TITLE_SEAL_C02,
]

const ASSET_DIR := "res://assets/ui/tower_training_screen/c01/"
const ASSET_PATHS := {
	ROLE_BACKGROUND: ASSET_DIR + "tower_training_background_imagegen_c01.png",
	ROLE_CARD_CHROME: ASSET_DIR + "tower_training_card_chrome_imagegen_c01.png",
	ROLE_STAGE_PANEL: ASSET_DIR + "tower_training_stage_panel_imagegen_c01.png",
	ROLE_STATS_PANEL: ASSET_DIR + "tower_training_stats_panel_imagegen_c01.png",
}
const EXPECTED_SIZES := {
	ROLE_BACKGROUND: Vector2i(1254, 1254),
	ROLE_CARD_CHROME: Vector2i(540, 252),
	ROLE_STAGE_PANEL: Vector2i(620, 419),
	ROLE_STATS_PANEL: Vector2i(623, 471),
}
const ASSET_DIR_C02 := "res://assets/ui/tower_training_screen/c02/"
const OPTIONAL_ASSET_PATHS := {
	ROLE_BACKGROUND_C02: ASSET_DIR_C02 + "tower_training_background_imagegen_c02.png",
	ROLE_STAGE_INTERIOR_C02: ASSET_DIR_C02 + "tower_training_stage_interior_imagegen_c02.png",
	ROLE_TITLE_FLOURISH_C02: ASSET_DIR_C02 + "tower_training_title_flourish_imagegen_c02.png",
	ROLE_TITLE_SEAL_C02: ASSET_DIR_C02 + "tower_training_title_seal_imagegen_c02.png",
}
# 16:9 풀블리드(cover 크롭), 무대 안창(stage_content_rect 381x186 비율), 왼쪽 방향
# 구름 장식(오른쪽은 런타임 미러), 정사각 낙관. 크기가 다르면 그 역할만 거부한다.
const OPTIONAL_EXPECTED_SIZES := {
	ROLE_BACKGROUND_C02: Vector2i(1920, 1080),
	ROLE_STAGE_INTERIOR_C02: Vector2i(1024, 500),
	ROLE_TITLE_FLOURISH_C02: Vector2i(512, 160),
	ROLE_TITLE_SEAL_C02: Vector2i(160, 160),
}
# UI-009 measured source-space windows. These are the transparent C01 bitmap's
# actual interior openings, not ratios derived from the outer texture bounds.
# Keep them beside the asset geometry so text/icon owners cannot silently drift
# back onto the painted scroll border.
const CARD_ICON_CONTENT_WINDOW_SOURCE_RECT := Rect2(70.0, 58.0, 58.0, 66.0)
const CARD_COST_CONTENT_WINDOW_SOURCE_RECT := Rect2(382.0, 88.0, 105.0, 42.0)
const STATS_CONTENT_WINDOW_SOURCE_RECT := Rect2(42.0, 36.0, 539.0, 401.0)

var _textures: Dictionary = {}
var _optional_textures: Dictionary = {}
var _optional_rejected_roles: Array[String] = []
# C01 4장의 GRT-042 계수(load_attempt_count == 4)와 분리한다. 선택 역할이 착지해도
# "승인 번들은 정확히 4회 로드" 라는 기존 씰 의미가 그대로 남는다.
var _optional_load_attempt_count := 0
var _rejected_roles: Array[String] = []
var _prewarm_attempted := false
var _bundle_ready := false
var _load_attempt_count := 0


func prewarm_all() -> Dictionary:
	if _prewarm_attempted:
		return get_debug_state()
	_prewarm_attempted = true
	if OS.get_environment(REMOVED_ROUTE_ENV) == "1":
		_rejected_roles.assign(ROLES)
		return get_debug_state()
	for role_value: Variant in ROLES:
		var role := str(role_value)
		var path := str(ASSET_PATHS.get(role, ""))
		_load_attempt_count += 1
		var texture := ProjectResourceLoader.load_imported_texture(
			path,
			"Tower training C01 asset is missing; keeping the complete legacy training UI",
			"Tower training C01 asset failed to load; keeping the complete legacy training UI"
		)
		if (
			texture == null
			or Vector2i(texture.get_size()) != EXPECTED_SIZES.get(role, Vector2i.ZERO)
		):
			_rejected_roles.append(role)
			continue
		_textures[role] = texture
	_bundle_ready = _textures.size() == ROLES.size() and _rejected_roles.is_empty()
	_prewarm_optional_roles()
	return get_debug_state()


func _prewarm_optional_roles() -> void:
	# C02 는 C01 번들이 완전할 때만 의미가 있다(무대 안창은 C01 무대 액자 안에 그려진다).
	if not _bundle_ready:
		return
	for role_value: Variant in OPTIONAL_ROLES:
		var role := str(role_value)
		var path := str(OPTIONAL_ASSET_PATHS.get(role, ""))
		if path.is_empty() or not ProjectResourceLoader.texture_resource_exists(path):
			continue
		_optional_load_attempt_count += 1
		var texture := ProjectResourceLoader.load_imported_texture(
			path,
			"Tower training C02 asset failed to resolve; keeping the C01 presentation",
			"Tower training C02 asset failed to load; keeping the C01 presentation"
		)
		if (
			texture == null
			or Vector2i(texture.get_size()) != OPTIONAL_EXPECTED_SIZES.get(role, Vector2i.ZERO)
		):
			_optional_rejected_roles.append(role)
			continue
		_optional_textures[role] = texture


func is_ready() -> bool:
	return _bundle_ready


func get_texture(role: String) -> Texture2D:
	if not _bundle_ready:
		return null
	var texture_value: Variant = _textures.get(role, null)
	return texture_value as Texture2D if texture_value is Texture2D else null


func get_optional_texture(role: String) -> Texture2D:
	if not _bundle_ready:
		return null
	var texture_value: Variant = _optional_textures.get(role, null)
	return texture_value as Texture2D if texture_value is Texture2D else null


func has_optional_texture(role: String) -> bool:
	return get_optional_texture(role) != null


func debug_set_optional_texture(role: String, texture: Variant) -> void:
	# 씰 전용: 아직 착지하지 않은 C02 역할을 픽스처 텍스처로 주입/제거한다.
	if not OPTIONAL_ROLES.has(role):
		return
	if texture is Texture2D:
		_optional_textures[role] = texture
	else:
		_optional_textures.erase(role)


func get_asset_paths() -> PackedStringArray:
	var paths := PackedStringArray()
	for role_value: Variant in ROLES:
		paths.append(str(ASSET_PATHS.get(str(role_value), "")))
	return paths


func get_optional_asset_paths() -> PackedStringArray:
	var paths := PackedStringArray()
	for role_value: Variant in OPTIONAL_ROLES:
		paths.append(str(OPTIONAL_ASSET_PATHS.get(str(role_value), "")))
	return paths


static func map_source_window_to_draw_rect(
	role: String,
	source_window: Rect2,
	draw_rect: Rect2
) -> Rect2:
	var source_size: Vector2i = EXPECTED_SIZES.get(role, Vector2i.ZERO)
	if source_size == Vector2i.ZERO or not source_window.has_area() or not draw_rect.has_area():
		return Rect2()
	var source_scale := Vector2(
		draw_rect.size.x / float(source_size.x),
		draw_rect.size.y / float(source_size.y)
	)
	return Rect2(
		draw_rect.position + source_window.position * source_scale,
		source_window.size * source_scale
	)


static func get_card_content_windows(draw_rect: Rect2) -> Dictionary:
	return {
		"icon": map_source_window_to_draw_rect(
			ROLE_CARD_CHROME,
			CARD_ICON_CONTENT_WINDOW_SOURCE_RECT,
			draw_rect
		),
		"cost": map_source_window_to_draw_rect(
			ROLE_CARD_CHROME,
			CARD_COST_CONTENT_WINDOW_SOURCE_RECT,
			draw_rect
		),
	}


static func get_stats_content_window(draw_rect: Rect2) -> Rect2:
	return map_source_window_to_draw_rect(
		ROLE_STATS_PANEL,
		STATS_CONTENT_WINDOW_SOURCE_RECT,
		draw_rect
	)


func get_debug_state() -> Dictionary:
	var loaded_roles: Array[String] = []
	var texture_classes: Dictionary = {}
	for role_value: Variant in ROLES:
		var role := str(role_value)
		var texture_value: Variant = _textures.get(role, null)
		if texture_value is Texture2D:
			loaded_roles.append(role)
			texture_classes[role] = (texture_value as Texture2D).get_class()
	return {
		"prewarm_attempted": _prewarm_attempted,
		"bundle_ready": _bundle_ready,
		"asset_count": ROLES.size(),
		"loaded_count": loaded_roles.size(),
		"loaded_roles": loaded_roles,
		"rejected_roles": _rejected_roles.duplicate(),
		"load_attempt_count": _load_attempt_count,
		"paths": ASSET_PATHS.duplicate(true),
		"expected_sizes": EXPECTED_SIZES.duplicate(true),
		"texture_classes": texture_classes,
		"fallback": "complete_legacy_training_ui" if not _bundle_ready else "none",
		"optional_loaded_roles": _optional_textures.keys(),
		"optional_rejected_roles": _optional_rejected_roles.duplicate(),
		"optional_load_attempt_count": _optional_load_attempt_count,
		"optional_paths": OPTIONAL_ASSET_PATHS.duplicate(true),
		"optional_expected_sizes": OPTIONAL_EXPECTED_SIZES.duplicate(true),
	}
