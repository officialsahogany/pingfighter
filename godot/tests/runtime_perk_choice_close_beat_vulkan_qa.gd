extends SceneTree

# 무공 선택 닫힘 여운 실창 픽셀 QA (화면 전환 연출 조사 2026-09-23 §5-1).
#
# 헤드리스 스모크는 계약·곡선·생산 경로 영수증을 봉인한다. 이 QA 는 생산 오버레이 렌더러가
# 실제 화면에서 어떻게 닫히는지 본다(1334x750, 가짜 전장 위에 실 한지 판·실 카드·실 아이콘).
#   A. 확정 프레임은 열린 판과 이어진다: 화면 가장자리 판 테두리가 그대로 남는다.
#   B. 판은 0.24초 동안 단조롭게 걷히고 그 뒤에는 가장자리에 아무것도 없다.
#   C. 고른 카드는 곡선 위 기대 위치에 실제로 그려지고 아래(패들 쪽)로 내려간다.
#   D. 흡수 창과 피드백이 끝난 뒤는 전장만 남는다(잔여 0).
# 반증: 같은 확정에서 여운만 떼면(흡수 효과에서 여운 키 삭제) 확정 프레임에 판이 즉시
# 사라진다(종전 칼 컷). 같은 전장을 두 번 찍은 변화(잡음)는 0 이어야 한다.

const TowerSliceFixture := preload("res://tests/support/tower_ascent_vertical_slice_fixture.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const RuntimePerkStarpointAbsorption := preload("res://scripts/characters/runtime_perk_starpoint_absorption.gd")
const CloseBeat := preload("res://scripts/hud/runtime_perk_choice_close_beat.gd")
const Language := preload("res://scripts/core/language_settings.gd")

const OUTPUT_DIR := "res://.godot/codex_captures/runtime_perk_choice_close_beat"
const VIEW := Vector2i(1334, 750)
const EDGE_BAND := 24
const CHANGED_DELTA := 24.0
const AGES: Array[float] = [0.06, 0.12, 0.24, 0.36, 0.48, 0.58]


class DynamicOwner:
	extends RefCounted

	var values: Dictionary = {
		"selected_character_type": "smasher",
		"current_stage": 1,
		"runtime_perk_levels": {},
		"runtime_perk_effective_levels": {},
		"runtime_perk_pending_choices": 0,
		"runtime_perk_starpoints": 0,
		"runtime_perk_gold": 0,
		"runtime_perk_choice_active": false,
		"runtime_accessory_slot_bonus": 0,
		"runtime_laurel_leaf_count": 0,
		"runtime_paddle_scale": 1.0,
		"runtime_paddle_base_width": 155.0,
		"runtime_paddle_base_height": 50.0,
		"player_paddle_width": 155.0,
		"player_paddle_height": 50.0,
		"player_paddle_scale": 1.0,
		"player_pos": Vector2(300.0, 700.0),
		"item_perk_level_bonus": 0,
		"viper_ignition_aura_active": false,
		"ball_vel": Vector2(0.0, 12.0),
		"player_collision_cooldown": 0.0,
	}

	func _get(property: StringName) -> Variant:
		return values.get(str(property), null)

	func _set(property: StringName, value: Variant) -> bool:
		values[str(property)] = value
		return true


class FakeOfferCatalog:
	extends RefCounted

	var choices: Array = []

	func get_choices(
		_character_type: String,
		_levels: Dictionary,
		_exclude_instant: bool,
		_target_count: int,
		_owner: Object = null,
		_registry: Object = null
	) -> Array:
		return choices.duplicate(true)


class FakeRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key, null)
		return value as Object if typeof(value) == TYPE_OBJECT else null

	func get_cached_instance(key: String) -> Object:
		return get_instance(key)


class ProbeCanvas:
	extends Node2D

	var renderer: Object
	var icon_renderer: Object
	var state: Object
	var catalog: Object
	var draw_overlay := true

	func _draw() -> void:
		# 가짜 전장: 어두운 바탕 + 밝은 경기장 + 패들(여운 도착점, 화면 아래 가운데).
		draw_rect(Rect2(Vector2.ZERO, Vector2(1334, 750)), Color(0.10, 0.12, 0.11), true)
		draw_rect(Rect2(Vector2(287, 0), Vector2(760, 750)), Color(0.30, 0.36, 0.33), true)
		draw_rect(Rect2(Vector2(590, 678), Vector2(155, 24)), Color(0.85, 0.80, 0.62), true)
		if draw_overlay and renderer != null:
			renderer.draw(self, state, catalog, Vector2(1334, 750), icon_renderer, null)


var _failures: Array[String] = []
var _metrics: Array[String] = []
var _viewport: SubViewport
var _canvas: ProbeCanvas
var _completed := false


func _init() -> void:
	TowerSliceFixture.begin_legacy_campaign()
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless") or RenderingServer.get_rendering_device() == null:
		_expect(false, "capture requires a real Vulkan window")
		await _finish()
		return
	Language.set_test_locale_override("ko")
	ThemeDB.fallback_font = load("res://assets/fonts/NanumSquareB.ttf")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT_DIR))
	_viewport = SubViewport.new()
	_viewport.size = VIEW
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(_viewport)
	_canvas = ProbeCanvas.new()
	_viewport.add_child(_canvas)
	var renderer: Object = RuntimePerkOverlayRenderer.new()
	# 선택 판 크롬만 굽는다. 전체 prewarm_assets() 는 수호령 컷인 원화 스레드 적재까지 걸어
	# 끝나기 전에 QA 가 닫히면 ObjectDB 누수로 남는다(GRT-005 계열, 이 QA 의 대상이 아님).
	renderer.prewarm_traditional_choice_assets()
	# 아이콘 렌더러는 쓰지 않는다(카드는 절차 문양으로 그린다). 그 prewarm 은 단독 스크립트 종료 때
	# 정적 캐시를 ObjectDB 누수로 남긴다(이 변경과 무관한 기존 성질). 이 QA 는 닫힘 안무를 본다.
	_canvas.renderer = renderer
	_canvas.icon_renderer = null
	await _close_beat_leg()
	await _counterproof_leg()
	_completed = true
	_canvas.queue_free()
	_viewport.queue_free()
	await process_frame
	await _finish()


func _close_beat_leg() -> void:
	var fixture := _make_fixture()
	var state: Object = fixture.state
	_canvas.state = state
	_canvas.catalog = fixture.catalog
	_expect(bool(state.is_choice_active()), "the choice opens")
	state.animation_time = 1.2
	state.selected_index = 1
	var card_rect: Rect2 = state.get_card_rects(Vector2(VIEW))[1]
	_canvas.draw_overlay = false
	var background := await _capture("background", true)
	var background_repeat := await _capture("background_repeat", false)
	_expect(_count(background, background_repeat, CHANGED_DELTA, Rect2i(Vector2i.ZERO, VIEW)) == 0, "the mock field recaptures without noise")
	_canvas.draw_overlay = true
	var opened := await _capture("open", true)
	state.choose_selected(fixture.owner, fixture.registry, Vector2(VIEW))
	_expect(not bool(state.is_choice_active()), "the pick closes the modal on the click frame")
	var first := await _capture("t000", true)
	var edge_open := _edge_ratio(opened, background)
	var edge_first := _edge_ratio(first, background)
	var continuity := _edge_ratio(first, opened)
	_metrics.append("edge vs field: open=%.4f t0=%.4f | t0 vs open=%.4f" % [edge_open, edge_first, continuity])
	_expect(edge_open > 0.5, "the open modal owns the screen edges (%.4f)" % edge_open)
	_expect(continuity <= 0.02, "the click frame keeps the open frame chrome (%.4f)" % continuity)
	var previous_edge := edge_first
	var previous_flight_y := -INF
	var elapsed := 0.0
	for age in AGES:
		state.update(age - elapsed, Vector2(VIEW), fixture.owner, fixture.registry)
		elapsed = age
		# 기대 곡선은 흡수가 실제로 푼 목표(없으면 화면 아래 가운데 대체점)로 계산한다.
		var effect: Dictionary = CloseBeat.get_effect(state)
		var target: Vector2 = effect.get("target_pos", Vector2.ZERO)
		if target == Vector2.ZERO:
			target = Vector2(float(VIEW.x) * 0.5, float(VIEW.y) * 0.92)
		var label := "t%03d" % int(round(age * 100.0))
		var frame := await _capture(label, true)
		var edge := _edge_ratio(frame, background)
		var receipt: Dictionary = CloseBeat.get_last_draw_receipt()
		var center: Vector2 = receipt.get("card_center", Vector2.ZERO)
		var scale_factor := float(receipt.get("card_scale", 0.0))
		var expected := CloseBeat.card_center(card_rect, target, age)
		var box_size := card_rect.size * CloseBeat.card_scale(age) * 0.6
		var card_box := Rect2i(Vector2i(expected - box_size * 0.5), Vector2i(box_size))
		var card_ratio := _ratio(frame, background, CHANGED_DELTA, card_box)
		_metrics.append("%s edge=%.4f card_center=(%.0f,%.0f) scale=%.3f card_box_changed=%.3f" % [label, edge, center.x, center.y, scale_factor, card_ratio])
		if age <= CloseBeat.BACKDROP_FADE_SEC + 0.001:
			_expect(edge < previous_edge, "%s: the frame chrome keeps fading (%.4f < %.4f)" % [label, edge, previous_edge])
		previous_edge = edge
		if age >= CloseBeat.BACKDROP_FADE_SEC - 0.001:
			_expect(edge <= 0.01, "%s: the frame chrome is gone (%.4f)" % [label, edge])
		_expect(center.distance_to(expected) <= 0.5, "%s: the drawn card sits on the curve (%.2fpx off)" % [label, center.distance_to(expected)])
		_expect(card_ratio >= 0.5, "%s: the card is really painted at its curve position (%.3f)" % [label, card_ratio])
		# 들림 구간은 위로 오른다. 하강 판정은 날아감 구간 표본끼리만 비교한다.
		if age > CloseBeat.LIFT_SEC:
			if previous_flight_y > -INF:
				_expect(center.y > previous_flight_y, "%s: the card heads down to the paddle" % label)
			previous_flight_y = center.y
	state.update(1.6 - elapsed, Vector2(VIEW), fixture.owner, fixture.registry)
	var ended := await _capture("t160_end", true)
	var residue := _count(ended, background, CHANGED_DELTA, Rect2i(Vector2i.ZERO, VIEW))
	_metrics.append("end residue=%d" % residue)
	_expect(residue == 0, "after the absorption and feedback only the field remains (%d)" % residue)
	_release_fixture(fixture)


func _counterproof_leg() -> void:
	var fixture := _make_fixture()
	var state: Object = fixture.state
	_canvas.state = state
	_canvas.catalog = fixture.catalog
	state.animation_time = 1.2
	state.selected_index = 1
	_canvas.draw_overlay = false
	var background := await _capture("counterproof_background", false)
	_canvas.draw_overlay = true
	state.choose_selected(fixture.owner, fixture.registry, Vector2(VIEW))
	var absorption: Object = state.get("_starpoint_absorption")
	(absorption.get("effect") as Dictionary).erase(RuntimePerkStarpointAbsorption.CHOICE_CLOSE_KEY)
	var cut := await _capture("counterproof_t000_old_cut", true)
	var edge_cut := _edge_ratio(cut, background)
	_metrics.append("counterproof t0 edge=%.4f" % edge_cut)
	_expect(edge_cut <= 0.01, "counterproof: without the beat the frame vanishes on the click frame (%.4f)" % edge_cut)
	_release_fixture(fixture)


# 가짜 레지스트리가 상태를 강참조하고 상태가 레지스트리를 잡으면 순환이 남는다(스모크 fake
# 레지스트리 순환 누수). 레그 끝에서 끊는다.
func _release_fixture(fixture: Dictionary) -> void:
	_canvas.state = null
	_canvas.catalog = null
	var registry: Object = fixture.get("registry", null)
	if registry != null:
		registry.set("instances", {})
	fixture.clear()


func _make_fixture() -> Dictionary:
	var owner := DynamicOwner.new()
	var state: Object = RuntimePerkState.new()
	var catalog: Object = RuntimePerkCatalog.new()
	var offers := FakeOfferCatalog.new()
	offers.choices = _passive_choices(catalog)
	var registry := FakeRegistry.new()
	registry.instances = {"runtime_perk_state": state, "runtime_perk_catalog": catalog}
	state.collect_star_points(1, "smasher", offers, owner, registry)
	return {"owner": owner, "state": state, "registry": registry, "catalog": catalog}


func _passive_choices(catalog: Object) -> Array:
	var picked: Array = []
	for entry_value in catalog.get_debug_perk_entries("smasher"):
		var entry: Dictionary = entry_value
		if str(entry.get("debug_group", "")) != "common":
			continue
		if str(entry.get("unlocks_skill", "")) != "" or bool(entry.get("is_mythic", false)):
			continue
		picked.append(entry.duplicate(true))
		if picked.size() == 3:
			break
	return picked


func _edge_ratio(a: Image, b: Image) -> float:
	var total := 0
	var changed := 0
	for y in range(0, VIEW.y, 2):
		for x in range(0, VIEW.x, 2):
			if x >= EDGE_BAND and x < VIEW.x - EDGE_BAND and y >= EDGE_BAND and y < VIEW.y - EDGE_BAND:
				continue
			total += 1
			if _delta(a.get_pixel(x, y), b.get_pixel(x, y)) >= CHANGED_DELTA:
				changed += 1
	return float(changed) / float(maxi(1, total))


func _ratio(a: Image, b: Image, threshold: float, region: Rect2i) -> float:
	var clipped := region.intersection(Rect2i(Vector2i.ZERO, VIEW))
	var total := 0
	var changed := 0
	for y in range(clipped.position.y, clipped.end.y, 2):
		for x in range(clipped.position.x, clipped.end.x, 2):
			total += 1
			if _delta(a.get_pixel(x, y), b.get_pixel(x, y)) >= threshold:
				changed += 1
	return float(changed) / float(maxi(1, total))


func _count(a: Image, b: Image, threshold: float, region: Rect2i) -> int:
	var count := 0
	for y in range(region.position.y, region.end.y, 2):
		for x in range(region.position.x, region.end.x, 2):
			if _delta(a.get_pixel(x, y), b.get_pixel(x, y)) >= threshold:
				count += 1
	return count


func _delta(a: Color, b: Color) -> float:
	return 255.0 * maxf(maxf(absf(a.r - b.r), absf(a.g - b.g)), absf(a.b - b.b))


func _capture(label: String, save: bool) -> Image:
	_canvas.queue_redraw()
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var image := _viewport.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	if save:
		image.save_png(ProjectSettings.globalize_path("%s/%s.png" % [OUTPUT_DIR, label]))
	return image


func _finish() -> void:
	_expect(_completed, "every leg reached its end")
	for line in _metrics:
		print("runtime_perk_choice_close_beat_vulkan_qa: " + line)
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("runtime_perk_choice_close_beat_vulkan_qa: ok")
	await process_frame
	ProjectResourceLoader.clear_caches()
	TowerSliceFixture.end_feature_flag_scope()
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append("runtime_perk_choice_close_beat_vulkan_qa: " + label)
