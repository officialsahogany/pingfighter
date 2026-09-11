extends SceneTree

# 전투 노드 좌측 필러의 "M 지도" 힌트는 제거됐다(2026-09-11 사용자 결정).
# 이 씰은 프로덕션 스크린-스페이스 드로어와 플레이필드 드로어 어느 쪽도 힌트를
# 다시 소유하지 않는지, 죽은 렌더러·현지화 키가 되살아나지 않는지 못 박는다.

const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const TowerAscentMapOverlayLocalization := preload(
	"res://scripts/tower_ascent/tower_ascent_map_overlay_localization.gd"
)

const REMOVED_RENDERER_PATH := "res://scripts/tower_ascent/tower_ascent_map_hint_renderer.gd"
const REMOVED_VISUAL_QA_PATH := "res://tools/tower_map_hint_pillar_visual_qa.gd"
const REMOVED_HUD_HINT_KEY := "tower_ascent.map_overlay.hud_hint"

var _failures: Array[String] = []


func _init() -> void:
	_verify_production_drawer_no_longer_owns_hint()
	_verify_playfield_drawer_no_longer_owns_hint()
	_verify_renderer_and_localization_removed()
	if _failures.is_empty():
		print("tower_ascent_map_hint_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_production_drawer_no_longer_owns_hint() -> void:
	var drawer: RefCounted = BattleSceneDrawer.new()
	_expect(
		not drawer.has_method("_draw_tower_ascent_map_hint"),
		"the production screen-space drawer must not expose a map hint draw pass"
	)
	_expect(
		drawer.get("_tower_ascent_map_hint_renderer") == null,
		"the production screen-space drawer must not construct a map hint renderer"
	)
	var source := FileAccess.get_file_as_string("res://scripts/core/battle_scene_drawer.gd")
	_expect(source.find("tower_ascent_map_hint_renderer.gd") < 0, "the drawer must not preload the removed hint renderer")
	_expect(source.find("_draw_tower_ascent_map_hint(") < 0, "the drawer draw sequence must not call a map hint pass")
	_expect(source.find("draw.scene.tower_map_hint") < 0, "the perf sample for the removed hint pass must be gone")
	drawer = null


func _verify_playfield_drawer_no_longer_owns_hint() -> void:
	var playfield_source := FileAccess.get_file_as_string("res://scripts/core/battle_playfield_scene_drawer.gd")
	_expect(playfield_source.find("TowerAscentMapHintRenderer") < 0, "the transformed playfield drawer must not own the hint")
	_expect(playfield_source.find("_tower_ascent_map_hint_renderer") < 0, "the transformed playfield path must not draw the hint")


func _verify_renderer_and_localization_removed() -> void:
	_expect(not ResourceLoader.exists(REMOVED_RENDERER_PATH), "the pillar map hint renderer must stay deleted")
	_expect(not ResourceLoader.exists(REMOVED_VISUAL_QA_PATH), "the pillar map hint visual QA tool must stay deleted")
	_expect(
		not TowerAscentMapOverlayLocalization.get_registered_keys().has(REMOVED_HUD_HINT_KEY),
		"the M 지도 HUD hint localization key must stay unregistered"
	)
	_expect(
		TowerAscentMapOverlayLocalization.get_missing_translation_locales().is_empty(),
		"removing the HUD hint key must leave every locale table complete"
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
