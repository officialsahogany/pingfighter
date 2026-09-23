extends SceneTree

const Layout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Field := preload("res://scripts/hud/stage1_pillar_ui_layout.gd")
const Fixture := preload("res://tests/support/hud_obstacle_fixture.gd")
const AiBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
const Prediction := preload("res://scripts/ai/boss_ai_prediction_state.gd")
var _failures: Array[String] = []

class SixSlots extends RefCounted:
	func get_max_skill_slots() -> int:
		return 6

class Forms extends RefCounted:
	var form := ""
	func is_horn_strawberry_transformed() -> bool:
		return form == "horn_strawberry"
	func is_odins_eye_transformed() -> bool:
		return form == "odins_eye"
	func is_baekrin_mount_active() -> bool:
		return form == "baekrin_mount"

func _init() -> void:
	var layout := Layout.new()
	for character in ["smasher", "viper", "soldier"]:
		for slots in [0, 3, 5, 6]:
			var ctx := {"selected_character_type": character, "max_slots": slots,
				"item_capacity": 4, "boss_card_top_limit": 73.0, "boss_card_size": Vector2(138, 120)}
			var obstacles := layout.build_obstacles(1334, 750, ctx)
			var same := layout.build_obstacles(1334, 750, ctx)
			_expect(is_same(obstacles, same), "same cached array instance")
			_expect(obstacles.is_read_only(), "published array is immutable")
			_expect(obstacles.size() == slots + 11, "PW3 per-slot faces plus exposed caps, tray backwall and N sockets")
			var anchors := Field.get_field_anchors(1334, 750, character, slots, 4, 73, Vector2(138, 120))
			_expect(anchors.gauge_center == Vector2(147, 650), "accepted gauge anchor x=147")
			for obstacle in obstacles:
				var id := str(obstacle.id)
				if id.begins_with("skill_orb_"):
					_expect(obstacle.center == anchors.skill_orb_centers[int(id.trim_prefix("skill_orb_"))] and obstacle.radius == 24.0, "skill socket matches anchor")
				elif obstacle.shape == "circle":
					var key: String = {"player_gauge": "gauge_center", "player_dash": "player_dash_center", "boss_orb": "boss_orb_center"}[id]
					_expect(obstacle.center == anchors[key] and obstacle.radius == 55.0, "main circle matches anchor")
				elif id == "item_tray_backwall":
					# 트레이 뒤 통로 봉쇄(사용자 요청 2026-09-22): 트레이 오른쪽 면부터 프레임 끝까지, 트레이와 같은 y 범위.
					var tray: Rect2 = anchors.item_tray_rect
					_expect(obstacle.rect == Rect2(tray.end.x, tray.position.y, 1334.0 - tray.end.x, tray.size.y), "tray backwall fills the gap to the frame edge")
					_expect(obstacle.rect.size.x >= 28.6, "the sealed gap was wide enough for the ball to squeeze into")
				else:
					_expect((anchors.item_tray_rect if id.begins_with("item_") else anchors.boss_card_rect).encloses(obstacle.rect), "slot/cap enclosed by shared tray")
				for spawn in [Vector2(667, 650), Vector2(667, 100), Vector2(667, 375)]:
					if obstacle.shape == "circle":
						_expect(spawn.distance_to(obstacle.center) > float(obstacle.radius) + 14.3, "central spawn clear of circle")
					else:
						_expect(not obstacle.rect.grow(14.3).has_point(spawn), "central spawn clear of tray")
	_expect(layout.build_obstacles(760, 750, {}).is_empty(), "760 has no bumper")
	var fixture := Fixture.new()
	var first: Array = fixture.context.hud_obstacles
	var second: Array = fixture.builder.build_update_context(fixture.owner).hud_obstacles
	_expect(is_same(first, second), "owner context preserves array reference")
	_expect(fixture.builder.hud_obstacle_layout.build_count == 1, "steady context does not rebuild obstacles")
	fixture.registry.modules["smasher_skill_config"] = SixSlots.new()
	var expanded: Dictionary = fixture.builder.build_update_context(fixture.owner)
	_expect(expanded.hud_obstacles.size() == 15, "live character max_slots=6 includes all empty sockets, tray backwall, no absent card tray")
	_expect(not is_same(first, expanded.hud_obstacles), "layout change replaces array")
	_test_ai_context(fixture, expanded.hud_obstacles)
	_test_tray_backwall_blocks_corridor()
	_test_active_forms(fixture)
	_test_item_slot_rect_sources()
	_finish()

# 슬롯 면의 출처(2026-09-23): 필드 앵커에 `item_slot_rects` 가 있으면 그대로(페이징 창의 이동 줄 오프셋 포함),
# 없으면 페이징 이전 격자를 용량만큼. 6c878a6a9 는 소비 쪽만 착지해 키가 없는 HEAD 에서 빌드가 오류로 끊겼다.
func _test_item_slot_rect_sources() -> void:
	var tray := Rect2(1250, 280, 50, 182)
	var legacy := Layout.resolve_item_slot_rects({"item_tray_rect": tray}, 4)
	_expect(legacy.size() == 4, "anchors without item_slot_rects fall back to one face per capacity slot")
	for index in range(legacy.size()):
		_expect(legacy[index] == Rect2(tray.position + Vector2(4, 4 + index * 44), Vector2(42, 42)), "fallback face %d keeps the pre-paging grid" % index)
		_expect(tray.encloses(legacy[index]), "fallback face %d stays inside the tray" % index)
	var paged: Array[Rect2] = [Rect2(1254, 304, 42, 42), Rect2(1254, 348, 42, 42)]
	var published := Layout.resolve_item_slot_rects({"item_tray_rect": tray, "item_slot_rects": paged}, 9)
	_expect(published == paged, "published item_slot_rects win over the capacity grid (paged window offsets)")
	var field := Field.get_field_anchors(1334, 750, "smasher", 5, 3, 48.0)
	var faces := Layout.resolve_item_slot_rects(field, 3)
	_expect(faces.size() == 3, "live field anchors resolve three faces for capacity 3")
	for face in faces:
		_expect((field.item_tray_rect as Rect2).encloses(face), "live field face stays inside the drawn tray")

# 아이템 트레이 뒤 통로는 실제 공 경로에서 벽처럼 동작해야 한다(사용자 보고 2026-09-22: "슬롯에 맞으면 튕기지 않고
# 계속 미끄러진다" = 트레이와 프레임 사이 34px 통로에서 벽↔트레이를 프레임마다 튕기며 내려갔다).
func _test_tray_backwall_blocks_corridor() -> void:
	var ball := Fixture.new(1334.0)
	ball.deps["paddle_bounce_controller"] = preload("res://scripts/ball/paddle_bounce_controller.gd").new()
	ball.deps["paddle_bounce_state"] = preload("res://scripts/ball/paddle_bounce_state.gd").new()
	var backwall := Rect2()
	for obstacle: Dictionary in ball.context.get("hud_obstacles", []):
		if str(obstacle.get("id", "")) == "item_tray_backwall":
			backwall = Rect2(obstacle.get("rect", Rect2()))
	_expect(backwall.has_area(), "the live ball context carries the tray backwall")
	if not backwall.has_area():
		return
	# 통로 가운데로 위에서 진입: 한 번 튕겨 나오고 통로 안에 머무르지 않아야 한다.
	var entry := Vector2(backwall.get_center().x, backwall.position.y - 60.0)
	var result: Dictionary = ball.launch(entry, Vector2(1.2, 9.0))
	var contacts := 0
	var inside := 0
	var backwall_contacts := 0
	var escaped := false
	for frame in range(40):
		if str(result.get("event", "")) == "hud_obstacle":
			contacts += 1
			if str(result.get("obstacle_id", "")) == "item_tray_backwall":
				backwall_contacts += 1
		var pos: Vector2 = ball.context.ball_pos
		if backwall.has_point(pos):
			inside += 1
		if pos.y < backwall.position.y - 40.0 and frame > 2:
			escaped = true
			break
		result = ball.tick()
	_expect(backwall_contacts >= 1, "a ball aimed into the corridor meets the backwall")
	_expect(inside == 0, "the ball never sits inside the sealed corridor (%d frames)" % inside)
	_expect(escaped, "the ball leaves the corridor upward instead of sliding along it")
	_expect(contacts <= 3, "no rattling: at most a few HUD contacts before leaving (%d)" % contacts)


func _test_ai_context(fixture: Object, expected_obstacles: Array) -> void:
	var builder := AiBuilder.new()
	var ai := builder.build_context(fixture.owner, fixture.registry)
	var obstacles: Array = ai.get("hud_obstacles", [])
	# Feedback28 A1 publishes the list through the common rope context. A6
	# constrains the prediction consumer, not the presence of this shared key.
	_expect(not obstacles.is_empty() and obstacles.is_read_only(), "wide AI context carries immutable HUD obstacles")
	_expect(var_to_bytes(obstacles) == var_to_bytes(expected_obstacles), "AI and ball contexts agree on current HUD geometry")
	var without_obstacles := ai.duplicate()
	without_obstacles.erase("hud_obstacles")
	var prediction := Prediction.new()
	for position in [Vector2(147, 650), Vector2(40, 300), Vector2(1290, 300)]:
		for velocity in [Vector2(-8, -8), Vector2(8, -8)]:
			var with_list := prediction.predict_exact_arrival_x(position, velocity, 0.0, 1334.0, 100.0, ai)
			var without_list := prediction.predict_exact_arrival_x(position, velocity, 0.0, 1334.0, 100.0, without_obstacles)
			_expect(is_equal_approx(with_list, without_list), "A6 arrival prediction remains independent of shared bumper geometry")
	var legacy := Fixture.new(760.0)
	var legacy_ai := builder.build_context(legacy.owner, legacy.registry)
	_expect(not legacy_ai.has("hud_obstacles") and not legacy_ai.has("hud_ropes"), "760 context remains free of wide HUD geometry")

func _test_active_forms(fixture: Object) -> void:
	var forms := Forms.new()
	fixture.registry.modules["mythic_item_runtime"] = forms
	fixture.registry.modules["lingpet_egg_runtime"] = forms
	var renderers := {
		"horn_strawberry": preload("res://scripts/hud/horn_strawberry_skill_pillar_renderer.gd").new(),
		"odins_eye": preload("res://scripts/hud/odins_eye_skill_pillar_renderer.gd").new(),
		"baekrin_mount": preload("res://scripts/hud/baekrin_mount_skill_pillar_renderer.gd").new(),
	}
	var base := {"gauge_gap": Field.PLAYER_SKILL_ORB_GAUGE_GAP}
	for form in renderers:
		fixture.registry.modules[form + "_skill_pillar_renderer"] = renderers[form]
		forms.form = form
		var renderer: Object = renderers[form]
		var legacy: Dictionary = renderer.build_skill_orb_context({"transformed": true, "mounted": true}, 0.0, null, base)
		var wide_base := base.duplicate()
		wide_base.field_anchors = Field.get_field_anchors(1334, 750, "smasher")
		var drawn: Dictionary = renderer.build_skill_orb_context({"transformed": true, "mounted": true}, 0.0, null, wide_base)
		var expected: Array = renderer.get_slot_positions(Vector2(147, 650), 55.0, 1.0, legacy)
		var actual: Array = renderer.get_slot_positions(Vector2(147, 650), 55.0, 1.0, drawn)
		_expect(var_to_bytes(expected) == var_to_bytes(actual), form + " wide orbit preserves rendered positions")
		var context: Dictionary = fixture.builder.build_update_context(fixture.owner)
		_expect(context.hud_obstacles.size() == actual.size() + 9, form + " replaces hidden ordinary sockets")
		for index in range(actual.size()):
			_expect(context.hud_obstacles[index + 1].center == actual[index], form + " rendered socket equals bumper")
		_expect(not legacy.has("field_anchors"), form + " legacy context key set unchanged")
	forms.form = ""
	_expect(fixture.builder.build_update_context(fixture.owner).hud_obstacles.size() == 15, "leaving form restores six configured sockets")

func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)

func _finish() -> void:
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("battle_hud_obstacle_layout_smoke: ok")
	quit(0 if _failures.is_empty() else 1)
