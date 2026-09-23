extends SceneTree

const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const BattleSkillIconPaths := preload("res://scripts/resources/battle_skill_icon_paths.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const SkillOrbTextureNormalizer := preload("res://scripts/resources/skill_orb_texture_normalizer.gd")

# 환격전 벽력완구 구슬은 형제 구슬과 같은 1254 캔버스·같은 금테 채움으로 그려졌다.
# 옛 256px 구슬의 모자란 채움을 메우던 crop-zoom 을 다시 태우면 금테가 HUD 구슬 가장자리까지 부푼다.
const BAZOOKA_ICON_PATH := "res://assets/sprites/skills/commando_bazooka_skill_orb_hwangyeok_v1.png"
const SIBLING_ICON_PATH := "res://assets/sprites/skills/commando_pistol_skill_orb_hwangyeok_v1.png"
const FILL_TOLERANCE := 0.02

var _failures: Array[String] = []


func _init() -> void:
	_verify_registry_uses_hwangyeok_bazooka_orb()
	_verify_bazooka_orb_skips_legacy_crop_zoom()
	_verify_commando_resource_map_keeps_authored_bazooka_orb()
	_verify_commando_unlock_alias_keeps_authored_bazooka_orb()

	if _failures.is_empty():
		print("commando_skill_orb_texture_normalizer_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_registry_uses_hwangyeok_bazooka_orb() -> void:
	_expect(
		str(BattleSkillIconPaths.COMMANDO_SKILL_ICON_PATHS.get("bazooka", "")) == BAZOOKA_ICON_PATH,
		"Commando bazooka skill orb should resolve to the Hwangyeok orb"
	)


func _verify_bazooka_orb_skips_legacy_crop_zoom() -> void:
	var source: Texture2D = _load_orb(BAZOOKA_ICON_PATH)
	_expect(source != null, "Hwangyeok bazooka orb should load")
	if source == null:
		return
	_expect(SkillOrbTextureNormalizer.normalize("bazooka", source) == source, "Hwangyeok bazooka orb should pass through the orb normalizer untouched")
	# 반증 기준: 목록에 남은 id(smasher_wheel)는 여전히 정규화된다 — 통과가 정규화기 전체 비활성의 공허 GREEN 이 아니다.
	var listed: Texture2D = SkillOrbTextureNormalizer.normalize("smasher_wheel", source)
	_expect(listed != null and listed != source and listed.get_width() == SkillOrbTextureNormalizer.NORMALIZED_SIZE, "listed orb ids should still be crop-zoom normalized")
	_assert_fill_matches_sibling(source, "authored Hwangyeok bazooka orb")


func _verify_commando_resource_map_keeps_authored_bazooka_orb() -> void:
	SkillOrbTextureNormalizer.clear_cache()
	var resources := BattleResources.new()
	var icon_map: Dictionary = resources._load_skill_icon_map({"bazooka": BAZOOKA_ICON_PATH})
	var icon: Texture2D = icon_map.get("bazooka", null)
	_expect(icon != null, "Commando skill icon map should expose the bazooka orb")
	_assert_fill_matches_sibling(icon, "Commando skill icon map bazooka orb")


func _verify_commando_unlock_alias_keeps_authored_bazooka_orb() -> void:
	SkillOrbTextureNormalizer.clear_cache()
	var renderer := RuntimePerkIconRenderer.new()
	var source: Dictionary = renderer._get_icon_source("soldier_unlock_bazooka")
	var texture: Texture2D = source.get("texture", null)
	_expect(texture != null, "Commando bazooka unlock alias should resolve through the runtime perk icon renderer")
	_assert_fill_matches_sibling(texture, "Commando bazooka unlock alias orb")


func _assert_fill_matches_sibling(texture: Texture2D, label: String) -> void:
	var sibling: Texture2D = _load_orb(SIBLING_ICON_PATH)
	_expect(texture != null and sibling != null, "%s and its Hwangyeok sibling orb should load" % label)
	if texture == null or sibling == null:
		return
	_expect(texture.get_size() == sibling.get_size(), "%s should keep the authored %s canvas like its siblings (got %s)" % [label, sibling.get_size(), texture.get_size()])
	var fill := _fill_ratio(texture)
	var sibling_fill := _fill_ratio(sibling)
	_expect(sibling_fill.x > 0.5 and sibling_fill.y > 0.5, "Hwangyeok sibling orb fill should be measurable (got %s)" % sibling_fill)
	_expect(
		absf(fill.x - sibling_fill.x) <= FILL_TOLERANCE and absf(fill.y - sibling_fill.y) <= FILL_TOLERANCE,
		"%s should fill the skill orb like its Hwangyeok siblings (%s vs %s)" % [label, fill, sibling_fill]
	)
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return
	var last := image.get_size() - Vector2i.ONE
	_expect(image.get_pixel(0, 0).a == 0.0, "%s top-left corner should stay transparent" % label)
	_expect(image.get_pixel(last.x, 0).a == 0.0, "%s top-right corner should stay transparent" % label)
	_expect(image.get_pixel(0, last.y).a == 0.0, "%s bottom-left corner should stay transparent" % label)
	_expect(image.get_pixel(last.x, last.y).a == 0.0, "%s bottom-right corner should stay transparent" % label)


func _fill_ratio(texture: Texture2D) -> Vector2:
	var image: Image = texture.get_image()
	if image == null or image.is_empty():
		return Vector2.ZERO
	var used_rect: Rect2i = image.get_used_rect()
	return Vector2(used_rect.size) / Vector2(image.get_size())


func _load_orb(path: String) -> Texture2D:
	return ProjectResourceLoader.load_texture(
		path,
		"Missing Commando skill orb at %s",
		"Failed to load Commando skill orb at %s"
	)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failures.append(message)
