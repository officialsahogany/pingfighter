extends SceneTree

const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const LingpetCompanionRenderer := preload("res://scripts/lingpet/lingpet_companion_renderer.gd")

const ROSTER_ROOT := "res://assets/sprites/lingpet/hwangyeokjeon_roster_v1/"
const TARGET_PET_IDS := [
	"maribo",
	"lunabi",
	"milkring",
	"volty",
	"lumion",
	"orbi",
	"red_dragon",
	"koyora",
	"monkeyring",
	"rabi",
	"onimaru",
	"rahoset",
	"orosha",
]
const EXCLUDED_PET_IDS := ["baekrin", "nekuring"]
const GROUND_WALK_REBUILT_PET_IDS := ["maribo", "lumion", "orbi", "koyora", "onimaru"]
const NORMALIZED_IDLE_FALLBACK_PET_IDS := ["maribo", "orbi", "koyora"]
const IDENTITY_FIX_EXPECTED_ASSET_IDS := {
	"lumion": "cmsm2n1dz0001adm6jdt5xrsu",
	"lunabi": "cmsm2n2q70003adm6sjnjwyi5",
	"rahoset": "cmsm2n42q0005adm697b2vr43",
	"onimaru": "cmsm2n5cr0007adm6z9ls1tmp",
}
const IDENTITY_FIX_ACCEPTED_END_FRAMES := {
	"lumion": 27,
	"lunabi": 25,
	"rahoset": 39,
	"onimaru": 26,
}
const MONKEYRING_CUTIN_ART_SHA256 := "32627190e0c48628040125fe7184c402889deb033ac1c8c6ba6aa31c7cd89b42"
const DISMISS_98_FRAME_PET_IDS := [
	"orbi",
	"koyora",
	"monkeyring",
	"rabi",
	"onimaru",
	"rahoset",
	"orosha",
]

var _errors: Array[String] = []


func _initialize() -> void:
	for pet_id: String in TARGET_PET_IDS:
		_validate_target_pet(pet_id)
	for pet_id: String in EXCLUDED_PET_IDS:
		_validate_excluded_pet(pet_id)
	_validate_milku_identity_lock()
	_validate_identity_fixes()
	_validate_ground_walk_pairs()

	if not _errors.is_empty():
		for error: String in _errors:
			push_error(error)
		quit(1)
		return
	print("guardian_spirit_hwangyeokjeon_visual_assets_smoke: ok")
	quit()


func _validate_target_pet(pet_id: String) -> void:
	var entry: Dictionary = LingpetCatalog.get_entry(pet_id)
	_require(not entry.is_empty(), "%s catalog entry is missing" % pet_id)
	_require(str(entry.get("id", "")) == pet_id, "%s compatibility id changed" % pet_id)
	var visuals: Dictionary = entry.get("visuals", {}) as Dictionary
	for visual_key_variant: Variant in visuals.keys():
		var visual_key := str(visual_key_variant)
		if not _is_identity_visual_key(visual_key):
			continue
		var path := str(visuals.get(visual_key, ""))
		_require(path.begins_with(ROSTER_ROOT), "%s/%s still points outside the Hwangyeokjeon roster: %s" % [pet_id, visual_key, path])
		_validate_texture(path, "%s/%s" % [pet_id, visual_key])

	_validate_grid(LingpetCatalog.get_visual_path(pet_id, "cutin_anim"), 7, 7, "%s/cutin_anim" % pet_id, 768)
	_validate_grid(LingpetCatalog.get_visual_path(pet_id, "cutin_dismiss_anim"), 14 if pet_id in DISMISS_98_FRAME_PET_IDS else 5, 7 if pet_id in DISMISS_98_FRAME_PET_IDS else 5, "%s/cutin_dismiss_anim" % pet_id, 768)
	_validate_grid(LingpetCatalog.get_visual_path(pet_id, "click_reaction_anim"), 14, 7, "%s/click_reaction_anim" % pet_id, 768)
	_validate_grid(LingpetCatalog.get_visual_path(pet_id, "companion_click_reaction_anim"), 14, 7, "%s/companion_click_reaction_anim" % pet_id, 128)
	if pet_id in DISMISS_98_FRAME_PET_IDS:
		_require(
			LingpetCatalog.get_visual_path(pet_id, "cutin_dismiss_anim") == LingpetCatalog.get_visual_path(pet_id, "click_reaction_anim"),
			"%s 98-frame fullscreen dismiss should alias its HQ click sheet" % pet_id
		)

	if pet_id == "orosha":
		_validate_grid(LingpetCatalog.get_visual_path(pet_id, "companion_idle"), 5, 5, "orosha/companion_idle")
		_validate_grid(LingpetCatalog.get_visual_path(pet_id, "companion_move_left"), 8, 6, "orosha/companion_move_left")
		_validate_grid(LingpetCatalog.get_visual_path(pet_id, "companion_move_right"), 8, 6, "orosha/companion_move_right")
		_validate_grid(LingpetCatalog.get_visual_path(pet_id, "companion_star_coil_bind"), 4, 4, "orosha/companion_star_coil_bind")
	else:
		_validate_grid(LingpetCatalog.get_visual_path(pet_id, "companion_walk"), 5, 5, "%s/companion_walk" % pet_id)
		if pet_id in GROUND_WALK_REBUILT_PET_IDS:
			var idle_path := str(LingpetCatalog.get_visual_path(pet_id, "companion_idle"))
			var left_path := str(LingpetCatalog.get_visual_path(pet_id, "companion_move_left"))
			var right_path := str(LingpetCatalog.get_visual_path(pet_id, "companion_move_right"))
			_validate_grid(idle_path, 5, 5, "%s/companion_idle" % pet_id)
			_validate_grid(left_path, 5, 5, "%s/companion_move_left" % pet_id)
			_validate_grid(right_path, 5, 5, "%s/companion_move_right" % pet_id)
			_require(left_path != right_path, "%s should use distinct directional left/right ground-walk sheets" % pet_id)
			_require(idle_path != left_path and idle_path != right_path, "%s should not reuse its breathing/idle sheet while moving" % pet_id)
			var expected_fallback := idle_path if pet_id in NORMALIZED_IDLE_FALLBACK_PET_IDS else right_path
			_require(
				LingpetCatalog.get_visual_path(pet_id, "companion_walk") == expected_fallback,
				"%s companion_walk fallback should use its accepted normalized sheet" % pet_id
			)


func _validate_excluded_pet(pet_id: String) -> void:
	var entry: Dictionary = LingpetCatalog.get_entry(pet_id)
	_require(not entry.is_empty(), "%s excluded catalog entry is missing" % pet_id)
	_require(str(entry.get("id", "")) == pet_id, "%s excluded compatibility id changed" % pet_id)
	var visuals: Dictionary = entry.get("visuals", {}) as Dictionary
	for path_variant: Variant in visuals.values():
		_require(not str(path_variant).begins_with(ROSTER_ROOT), "%s was incorrectly included in the redesign" % pet_id)


func _validate_milku_identity_lock() -> void:
	var manifest_source := FileAccess.get_file_as_string(ROSTER_ROOT + "runtime_asset_manifest.json")
	var manifest_variant: Variant = JSON.parse_string(manifest_source)
	_require(manifest_variant is Dictionary, "Guardian Spirit runtime manifest should parse as a Dictionary")
	if not manifest_variant is Dictionary:
		return
	var manifest := manifest_variant as Dictionary
	var pets := manifest.get("pets", {}) as Dictionary
	var milku := pets.get("milkring", {}) as Dictionary
	for animation_key: String in ["cutin", "click"]:
		var animation := milku.get(animation_key, {}) as Dictionary
		var first_frame_hash := str(animation.get("first_frame_sha256", ""))
		_require(not first_frame_hash.is_empty(), "Milku %s should record its first-frame hash" % animation_key)
		_require(first_frame_hash == str(animation.get("last_frame_sha256", "")), "Milku %s should return to its exact first frame" % animation_key)
	var identity_lock := milku.get("identity_lock", {}) as Dictionary
	_require(str(identity_lock.get("character_id", "")) == "cmskz5saq0020n783p3xkyvcf", "Milku acquire and click sheets should retain the Hwangyeokjeon character anchor")
	var anchor_pose_id := str(identity_lock.get("anchor_pose_id", ""))
	_require(anchor_pose_id == "cmskz5sb80022n783g44r03hw", "Milku acquire and click sheets should retain the canonical outfit pose")
	var motions := identity_lock.get("motions", {}) as Dictionary
	for motion_name: String in ["front_reveal_loop", "front_click_reaction"]:
		var motion := motions.get(motion_name, {}) as Dictionary
		_require(str(motion.get("first_frame_pose_id", "")) == anchor_pose_id, "Milku %s should start from the canonical outfit pose" % motion_name)
		_require(str(motion.get("last_frame_pose_id", "")) == anchor_pose_id, "Milku %s should return to the canonical outfit pose" % motion_name)
		_require(not str(motion.get("spritesheet_id", "")).is_empty(), "Milku %s should record its accepted AutoSprite sheet" % motion_name)


func _validate_identity_fixes() -> void:
	var manifest_source := FileAccess.get_file_as_string(ROSTER_ROOT + "runtime_asset_manifest.json")
	var manifest_variant: Variant = JSON.parse_string(manifest_source)
	_require(manifest_variant is Dictionary, "Guardian Spirit identity-fix manifest should parse as a Dictionary")
	if not manifest_variant is Dictionary:
		return
	var manifest := manifest_variant as Dictionary
	_require(int(manifest.get("version", 0)) >= 5, "Guardian Spirit runtime manifest should carry the native ground-walk revision")
	var pets := manifest.get("pets", {}) as Dictionary
	for pet_id_variant: Variant in IDENTITY_FIX_EXPECTED_ASSET_IDS.keys():
		var pet_id := str(pet_id_variant)
		var pet := pets.get(pet_id, {}) as Dictionary
		var click := pet.get("click", {}) as Dictionary
		_require(
			str(click.get("first_frame_sha256", "")) == str(click.get("last_frame_sha256", "")),
			"%s click Live2D should return to its exact first frame" % pet_id
		)
		_require(
			int(click.get("accepted_source_end_frame", -1)) == int(IDENTITY_FIX_ACCEPTED_END_FRAMES[pet_id]),
			"%s click Live2D should preserve its reviewed neutral-to-peak source arc" % pet_id
		)
		var identity_lock := pet.get("identity_lock", {}) as Dictionary
		_require(
			str(identity_lock.get("asset_id", "")) == str(IDENTITY_FIX_EXPECTED_ASSET_IDS[pet_id]),
			"%s click Live2D should retain its reveal-frame AutoSprite anchor" % pet_id
		)
		_require(
			not str(identity_lock.get("costume_contract", "")).is_empty(),
			"%s identity lock should document the immutable outfit and prop contract" % pet_id
		)
		var motions := identity_lock.get("motions", {}) as Dictionary
		var reaction := motions.get("front_click_reaction", {}) as Dictionary
		_require(
			int(reaction.get("accepted_source_end_frame", -1)) == int(IDENTITY_FIX_ACCEPTED_END_FRAMES[pet_id]),
			"%s identity lock and runtime temporal repack should agree" % pet_id
		)
		_require(
			str(reaction.get("temporal_repack", "")).contains("final frame byte-identical to first"),
			"%s identity lock should record the exact seamless-loop contract" % pet_id
		)

	var rahoset_lock := (pets.get("rahoset", {}) as Dictionary).get("identity_lock", {}) as Dictionary
	_require(str(rahoset_lock.get("costume_contract", "")).contains("feathered wings"), "Rahoset identity lock should require pale feathered wings")
	var onimaru_lock := (pets.get("onimaru", {}) as Dictionary).get("identity_lock", {}) as Dictionary
	_require(str(onimaru_lock.get("costume_contract", "")).contains("long rigid brown wooden club"), "Onimaru identity lock should require the same rigid spiked club")

	var monkeyring := pets.get("monkeyring", {}) as Dictionary
	var monkeyring_art := monkeyring.get("cutin_art", {}) as Dictionary
	_require(
		str(monkeyring_art.get("identity_contract", "")).contains("accepted reveal sheet"),
		"Ppanamong static art should be pinned to the accepted reveal-frame identity"
	)
	var monkeyring_art_path := str(LingpetCatalog.get_visual_path("monkeyring", "cutin_art"))
	_require(
		FileAccess.get_sha256(monkeyring_art_path).to_lower() == MONKEYRING_CUTIN_ART_SHA256,
		"Ppanamong static art should exactly match the accepted reveal frame 0"
	)


func _validate_ground_walk_pairs() -> void:
	var manifest_source := FileAccess.get_file_as_string(ROSTER_ROOT + "runtime_asset_manifest.json")
	var manifest_variant: Variant = JSON.parse_string(manifest_source)
	_require(manifest_variant is Dictionary, "Guardian Spirit ground-walk manifest should parse as a Dictionary")
	if not manifest_variant is Dictionary:
		return
	var manifest := manifest_variant as Dictionary
	_require(int(manifest.get("version", 0)) >= 5, "Guardian Spirit ground-walk manifest should be version 5 or newer")
	var pets := manifest.get("pets", {}) as Dictionary
	var renderer := LingpetCompanionRenderer.new()
	for pet_id: String in GROUND_WALK_REBUILT_PET_IDS:
		var pet := pets.get(pet_id, {}) as Dictionary
		var pair := pet.get("ground_walk_pair", {}) as Dictionary
		_require(not pair.is_empty(), "%s should record its accepted native ground-walk pair" % pet_id)
		var directions := pair.get("directions", {}) as Dictionary
		for direction: String in ["left", "right"]:
			var motion := directions.get(direction, {}) as Dictionary
			_require(not str(motion.get("asset_id", "")).is_empty(), "%s/%s ground walk should record its AutoSprite asset" % [pet_id, direction])
			_require(not str(motion.get("spritesheet_id", "")).is_empty(), "%s/%s ground walk should record its accepted AutoSprite sheet" % [pet_id, direction])
			_require(
				str(motion.get("first_frame_sha256", "")) == str(motion.get("last_frame_sha256", "")),
				"%s/%s ground walk should return to its exact first frame" % [pet_id, direction]
			)
			var metrics := motion.get("metrics", {}) as Dictionary
			_require(
				float(metrics.get("lower_40pct_mean_delta", 0.0)) >= 0.02,
				"%s/%s ground walk should have readable lower-body motion" % [pet_id, direction]
			)
		var left_path := str(LingpetCatalog.get_visual_path(pet_id, "companion_move_left"))
		var right_path := str(LingpetCatalog.get_visual_path(pet_id, "companion_move_right"))
		_require(
			FileAccess.get_sha256(left_path).to_lower() != FileAccess.get_sha256(right_path).to_lower(),
			"%s directional left/right ground-walk sheets should not be byte-identical" % pet_id
		)
		var left_texture := load(left_path) as Texture2D
		var right_texture := load(right_path) as Texture2D
		if left_texture == null or right_texture == null:
			continue
		var shared_config := {
			"walk_texture": right_texture,
			"move_left_texture": left_texture,
			"move_right_texture": right_texture,
			"motion_speed_ratio": 1.0,
		}
		var left_config := shared_config.duplicate()
		left_config["face_left"] = true
		var left_state: Dictionary = renderer.resolve_companion_sprite_state_for_tests(left_config)
		_require(str(left_state.get("visual_key", "")) == "companion_move_left", "%s left patrol should select its left walk sheet" % pet_id)
		_require(left_state.get("texture", null) == left_texture, "%s left patrol should resolve the catalog left texture" % pet_id)
		_require(not bool(left_state.get("flip", true)), "%s dedicated left walk texture should render without an additional runtime flip" % pet_id)
		var right_config := shared_config.duplicate()
		right_config["face_left"] = false
		var right_state: Dictionary = renderer.resolve_companion_sprite_state_for_tests(right_config)
		_require(str(right_state.get("visual_key", "")) == "companion_move_right", "%s right patrol should select its right walk sheet" % pet_id)
		_require(right_state.get("texture", null) == right_texture, "%s right patrol should resolve the catalog right texture" % pet_id)
		_require(not bool(right_state.get("flip", true)), "%s dedicated right walk texture should render without an additional runtime flip" % pet_id)


func _is_identity_visual_key(visual_key: String) -> bool:
	if visual_key == "cutin_vfx_anim":
		return false
	return visual_key.begins_with("companion_") or visual_key in [
		"cutin_art",
		"cutin_anim",
		"cutin_dismiss_anim",
		"click_reaction_anim",
	]


func _validate_texture(path: String, label: String) -> void:
	_require(not path.is_empty(), "%s path is empty" % label)
	if path.is_empty():
		return
	_require(ResourceLoader.exists(path), "%s file is missing: %s" % [label, path])
	if not ResourceLoader.exists(path):
		return
	var texture := load(path) as Texture2D
	_require(texture != null, "%s failed to load as Texture2D: %s" % [label, path])
	if texture == null:
		return
	_require(texture.get_width() > 1 and texture.get_height() > 1, "%s loaded with invalid dimensions" % label)


func _validate_grid(path: String, cols: int, rows: int, label: String, minimum_cell_size: int = 1) -> void:
	_validate_texture(path, label)
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var texture := load(path) as Texture2D
	if texture == null:
		return
	_require(texture.get_width() % cols == 0, "%s width is not divisible by %d" % [label, cols])
	_require(texture.get_height() % rows == 0, "%s height is not divisible by %d" % [label, rows])
	_require(texture.get_width() / cols == texture.get_height() / rows, "%s cells are not square" % label)
	_require(texture.get_width() / cols >= minimum_cell_size, "%s imported cell size is below %dpx" % [label, minimum_cell_size])


func _require(condition: bool, message: String) -> void:
	if not condition:
		_errors.append(message)
