extends SceneTree

# 장착 초식 칸이 초식 구슬을 그리는지 봉인한다(사용자 2026-10-04 "혈영참은 초식 획득후에도 정보창 슬롯에
# 책그림으로 보이는 문제"). 혈영참(dark_blade)·화랑비천각(core_flip)은 비급 무공 ID 가 초식 ID 와 같아서,
# 무공 이름공간(draw_icon)은 그 ID 로 비급 책 표지와 획득 "+" 표식을 고른다(비급 카드 계약, 유지).
# 1) 실제 정보창 경로(CharacterInfoOverlay._draw_skill_slots → 초식 칸 프리젠터)가 초식 이름공간
#    (draw_skill_icon)으로만 그리는가. 2) 그 이름공간이 모든 초식에서 자기 구슬을 고르고, 무공 이름공간과
#    갈리는 초식은 이름이 같은 두 초식뿐인가. 3) 비급 카드는 그대로 책 표지와 표식인가.

const CharacterInfoOverlay := preload("res://scripts/hud/character_info_overlay.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const SkillOrbTextureNormalizer := preload("res://scripts/resources/skill_orb_texture_normalizer.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")

# 비급 무공 ID 와 초식 ID 가 같은 초식(무공 이름공간이 초식 구슬을 가리는 유일한 집합).
const SHARED_MANUAL_SKILL_IDS := ["dark_blade", "core_flip"]
# 사용자 화면의 세린 장착(선풍각·무영발·월영참·혈영참)에 화랑비천각을 더한 5칸.
const VIPER_EQUIPPED := ["shadow_step", "marshal_kick", "blade_rush", "dark_blade", "core_flip"]
const SKILL_SECTION_RECT := Rect2(40.0, 100.0, 1180.0, 260.0)
const PROBE_ICON_RECT := Rect2(8.0, 8.0, 64.0, 64.0)
const PERK_ONLY_ID := "blade_amp"
const UNKNOWN_ID := "equipped_skill_namespace_smoke_unknown"


class IconRendererSpy:
	extends RefCounted

	var real: Object = null
	var calls: Array[String] = []
	var results: Dictionary = {}

	func draw_icon(canvas: CanvasItem, skill_id: String, rect: Rect2, alpha: float = 1.0, active: bool = true, tint: Color = Color.WHITE) -> bool:
		calls.append("draw_icon:%s" % skill_id)
		return bool(real.draw_icon(canvas, skill_id, rect, alpha, active, tint))

	func draw_skill_icon(canvas: CanvasItem, skill_id: String, rect: Rect2, alpha: float = 1.0, active: bool = true, tint: Color = Color.WHITE) -> bool:
		calls.append("draw_skill_icon:%s" % skill_id)
		var drawn := bool(real.draw_skill_icon(canvas, skill_id, rect, alpha, active, tint))
		results[skill_id] = drawn
		return drawn


class SkillSlotProbe:
	extends Node2D

	var overlay: Object = null
	var spy: IconRendererSpy = null
	var snapshot: Dictionary = {}
	var section_rect := Rect2()
	var probe_rect := Rect2()
	var perk_only_id := ""
	var unknown_id := ""
	var draw_count := 0
	var fallback_results: Dictionary = {}

	func _draw() -> void:
		draw_count += 1
		overlay.call("_draw_skill_slots", self, null, null, section_rect, ThemeDB.fallback_font, Vector2(-4000.0, -4000.0), {}, "viper", snapshot, spy)
		# 초식 구슬이 없는 ID 는 draw_icon 조회로 넘어간다(무공 인장은 그리고, 모르는 ID 는 그리지 않는다).
		fallback_results[perk_only_id] = bool(spy.real.draw_skill_icon(self, perk_only_id, probe_rect, 1.0, true))
		fallback_results[unknown_id] = bool(spy.real.draw_skill_icon(self, unknown_id, probe_rect, 1.0, true))


var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var renderer := RuntimePerkIconRenderer.new()
	renderer.prewarm_assets()
	_test_skill_namespace_sources(renderer)
	_test_manual_card_contract_kept(renderer)

	var config := ViperSkillConfig.new()
	config.equipped_skills = VIPER_EQUIPPED.duplicate()
	var snapshot: Dictionary = config.get_snapshot()
	_expect((snapshot.get("equipped_skills", []) as Array) == VIPER_EQUIPPED, "fixture should equip the five Serin skills through the real skill config")
	_expect(int(snapshot.get("max_slots", 0)) >= VIPER_EQUIPPED.size(), "fixture should fit every equipped skill into a slot")

	var spy := IconRendererSpy.new()
	spy.real = renderer
	var probe := SkillSlotProbe.new()
	probe.overlay = CharacterInfoOverlay.new()
	probe.spy = spy
	probe.snapshot = snapshot
	probe.section_rect = SKILL_SECTION_RECT
	probe.probe_rect = PROBE_ICON_RECT
	probe.perk_only_id = PERK_ONLY_ID
	probe.unknown_id = UNKNOWN_ID
	get_root().add_child(probe)
	probe.queue_redraw()
	for _frame in range(3):
		await process_frame
	_test_production_slot_route(probe, spy)
	_finish()


func _test_skill_namespace_sources(renderer: Object) -> void:
	var diverging: Array[String] = []
	for key: Variant in RuntimePerkIconRenderer.SKILL_ICON_PATHS.keys():
		var skill_id := str(key)
		var orb_path := str(RuntimePerkIconRenderer.SKILL_ICON_PATHS[skill_id])
		var skill_cache: Dictionary = renderer.get("_skill_source_cache")
		_expect(skill_cache.has(skill_id), "%s skill-namespace source should be filled by the renderer prewarm, not by the first draw" % skill_id)
		var skill_texture: Texture2D = renderer.call("_get_skill_icon_source", skill_id).get("texture", null) as Texture2D
		var orb_texture: Texture2D = SkillOrbTextureNormalizer.normalize(skill_id, renderer.call("_get_texture", orb_path) as Texture2D)
		_expect(skill_texture != null and skill_texture == orb_texture, "%s equipped slot should draw its own skill orb %s" % [skill_id, orb_path])
		var perk_texture: Texture2D = renderer.call("_get_icon_source", skill_id).get("texture", null) as Texture2D
		if perk_texture != skill_texture:
			diverging.append(skill_id)
	diverging.sort()
	var expected: Array[String] = []
	for skill_id: String in SHARED_MANUAL_SKILL_IDS:
		expected.append(skill_id)
	expected.sort()
	_expect(diverging == expected, "only the skills that share a manual perk id should change art between namespaces (got %s)" % [diverging])
	print("CHARACTER_INFO_SKILL_NAMESPACE skills=%d diverging=%s" % [RuntimePerkIconRenderer.SKILL_ICON_PATHS.size(), ",".join(diverging)])


func _test_manual_card_contract_kept(renderer: Object) -> void:
	for skill_id: String in SHARED_MANUAL_SKILL_IDS:
		var manual_path := str(RuntimePerkIconRenderer.MANUAL_ICON_PATHS.get(skill_id, ""))
		var orb_path := str(RuntimePerkIconRenderer.SKILL_ICON_PATHS.get(skill_id, ""))
		_expect(manual_path != "" and orb_path != "" and manual_path != orb_path, "%s should keep distinct manual-cover and skill-orb art" % skill_id)
		_expect(str(renderer.call("get_icon_path", skill_id)) == manual_path, "%s acquisition cards (perk namespace) should keep the manual cover" % skill_id)
		_expect(bool(renderer.call("_needs_unlock_badge", skill_id)), "%s acquisition cards should keep the unlock badge" % skill_id)
		var perk_texture: Texture2D = renderer.call("_get_icon_source", skill_id).get("texture", null) as Texture2D
		_expect(perk_texture != null and perk_texture.resource_path == manual_path, "%s perk-namespace source should stay the manual cover" % skill_id)
		var skill_texture: Texture2D = renderer.call("_get_skill_icon_source", skill_id).get("texture", null) as Texture2D
		var orb_texture: Texture2D = renderer.call("_get_texture", orb_path) as Texture2D
		_expect(skill_texture != null and skill_texture == orb_texture and skill_texture != perk_texture, "%s skill-namespace source should be the skill orb, not the manual cover" % skill_id)


func _test_production_slot_route(probe: SkillSlotProbe, spy: IconRendererSpy) -> void:
	_expect(probe.draw_count > 0, "skill slot probe should receive a live draw callback")
	var drawn_ids: Array = []
	for id_value: Variant in probe.overlay.get("_skill_slot_id_cache"):
		drawn_ids.append(str(id_value))
	_expect(drawn_ids == VIPER_EQUIPPED, "the real overlay draw cache should hold the five equipped skills (got %s)" % [drawn_ids])
	for skill_id: String in VIPER_EQUIPPED:
		_expect(spy.calls.has("draw_skill_icon:%s" % skill_id), "%s equipped slot should draw through the skill namespace" % skill_id)
		_expect(not spy.calls.has("draw_icon:%s" % skill_id), "%s equipped slot must not use the perk namespace (manual book cover)" % skill_id)
		_expect(bool(spy.results.get(skill_id, false)), "%s equipped slot should draw a real icon instead of the fallback symbol" % skill_id)
	_expect(bool(probe.fallback_results.get(PERK_ONLY_ID, false)), "an id without skill-orb art should fall back to the perk lookup")
	_expect(not bool(probe.fallback_results.get(UNKNOWN_ID, true)), "an unknown id should report no icon so the slot draws its fallback symbol")
	print("CHARACTER_INFO_SKILL_SLOT_ROUTE calls=%s" % ",".join(spy.calls))


func _finish() -> void:
	if _failures.is_empty():
		print("character_info_equipped_skill_icon_namespace_smoke: ok")
		quit(0)
	else:
		for failure: String in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
