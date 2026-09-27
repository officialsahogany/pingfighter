extends SceneTree

# 보스 스킬카드 HUD 범퍼 전 층 게시(실플레이 7차, 2026-09-16): 2·5·6·7층은 카드 rect 를 게시하지 않아
# 기본 크기 트레이 캡만 남았고, 3장째부터 공이 지나갔다. 이제 1·3·4층과 같은 계약으로 층 필러 드로어가
# 그리기와 같은 hud_context 로 카드 1~N 장 전부를 게시하고(표시 rect = 충돌 rect), 트레이 캡은 실제
# 트레이를 따른다. 층·변형마다 3장째 이후 카드에 실제 충돌 검출기로 공을 쏘아 이벤트를 판정한다.
# 코덱스 리뷰(d868d7e49..f48d9bbea) 반영: (1) 실제 payload 경로에서 플레이어가 친 공만 그 카드의 쿨을 비운다
# (reset_slot_cooldown 이 2·5·6·7층 + 원숭의 숲 상태에 있다; 점수 이벤트로 열리는 지굴원군/연쇄거미줄발사는 열린 뒤에만),
# (2) 원숭의 숲(2층 이벤트 전투) 카드 레일도 게시되고 표시 rect 가 움직이면 캐시가 다시 만들어진다.

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Context := preload("res://scripts/hud/battle_hud_obstacle_context.gd")
const Obstacles := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Detector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const Stage1Pillar := preload("res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd")
const Payload := preload("res://scripts/ball/hud_obstacle_payload_resolver.gd")
const View := preload("res://scripts/core/battle_view_layout.gd")

# 점수 이벤트로 열리는 카드: 열리기 전 payload 거부, 열린 뒤 준비. {skill_id: [substate 프로퍼티, 플래그]}
const GATED := {
	"friend_moles": ["molewang_state", "friend_moles_triggered"],
	"spider_rage": ["arachne_state", "rage_triggered"],
}

const STAGES := {
	2: {
		"drawer": ["stage2_pillar_scene_drawer", "res://scripts/stages/stage2/stage2_pillar_scene_drawer.gd"],
		"state": ["stage2_boss_skill_state", "res://scripts/stages/stage2/stage2_boss_variant_skill_state.gd"],
		"renderer": ["stage2_boss_skill_hud_renderer", "res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd"],
		"skills_key": "stage2_boss_skill_hud_skills",
		"variants": ["cheongringwi", "molewang", "arachne"],
	},
	5: {
		"drawer": ["stage5_hongryun_pillar_scene_drawer", "res://scripts/stages/stage5/stage5_hongryun_pillar_scene_drawer.gd"],
		"state": ["stage5_hongryun_state", "res://scripts/stages/stage5/stage5_hongryun_state.gd"],
		"renderer": ["stage5_hongryun_boss_skill_hud_renderer", "res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd"],
		"skills_key": "stage5_boss_skill_hud_skills",
		"variants": ["hongryun"],
	},
	6: {
		"drawer": ["stage6_tetriser_pillar_scene_drawer", "res://scripts/stages/stage6/stage6_tetriser_pillar_scene_drawer.gd"],
		"state": ["stage6_tetriser_state", "res://scripts/stages/stage6/stage6_tetriser_state.gd"],
		"renderer": ["stage6_tetriser_boss_skill_hud_renderer", "res://scripts/stages/stage6/stage6_tetriser_boss_skill_hud_renderer.gd"],
		"skills_key": "stage6_boss_skill_hud_skills",
		"variants": ["tetriser"],
	},
	7: {
		"drawer": ["stage7_akamu_pillar_scene_drawer", "res://scripts/stages/stage7/stage7_akamu_pillar_scene_drawer.gd"],
		"state": ["stage7_akamu_state", "res://scripts/stages/stage7/stage7_akamu_state.gd"],
		"renderer": ["stage7_akamu_boss_skill_hud_renderer", "res://scripts/stages/stage7/stage7_akamu_boss_skill_hud_renderer.gd"],
		"skills_key": "stage7_boss_skill_hud_skills",
		"variants": ["akamu"],
	},
}

var _failures: Array[String] = []


class HudOwner extends Fixture.SelectionOwner:
	var gameplay_modules: Object


# 원숭의 숲 조우: 탑 흐름 owner 의 발표용 getter 만 흉내 낸다(PresentationLookup.encounter 가 읽는 계약).
class FlowOwner extends RefCounted:
	var encounter_id := "monkey_forest"
	func get_event_combat_presentation_encounter() -> Dictionary:
		return {"encounter_id": encounter_id} if not encounter_id.is_empty() else {}


func _init() -> void:
	for stage in STAGES.keys():
		_verify_stage(int(stage), STAGES[stage])
	_verify_monkey_forest()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("boss_card_collider_all_stages_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _verify_stage(stage: int, spec: Dictionary) -> void:
	var owner := HudOwner.new()
	var registry := Fixture.Registry.new()
	var state: Object = load(spec.state[1]).new()
	var renderer: Object = load(spec.renderer[1]).new()
	registry.modules[spec.state[0]] = state
	registry.modules[spec.renderer[0]] = renderer
	registry.modules[spec.drawer[0]] = load(spec.drawer[1]).new()
	# 장애물 컨텍스트는 스테이지1 필러 드로어의 HUD 드로어를 거쳐 층 드로어에 위임한다.
	registry.modules["stage1_pillar_scene_drawer"] = Stage1Pillar.new()
	owner.set("gameplay_modules", registry)
	owner.set("current_stage", stage)
	owner.set("playfield_width", 1334.0)
	var context_builder := Context.new()
	for variant in spec.variants:
		owner.set("stage_boss_variant", variant)
		if state.has_method("sync_variant_for_stage_entry"):
			state.sync_variant_for_stage_entry({"stage_boss_variant": variant, "current_stage": stage})
		if state.has_method("reset"):
			state.reset()
		var label := "stage %d %s" % [stage, variant]
		var expected: int = state.get_hud_context(null, {"current_stage": stage}).get(spec.skills_key, []).size()
		_expect(expected >= 2, "%s: production HUD lists at least two boss skills (%d)" % [label, expected])
		var context := context_builder.build(owner, 1334.0, 750.0)
		var cards: Array = context.get("boss_cards", [])
		_expect(cards.size() == expected, "%s: every displayed card publishes a physical rect (%d/%d)" % [label, cards.size(), expected])
		var obstacles := Obstacles.new().build_obstacles(1334.0, 750.0, context)
		var ball_context := {"width": 1334.0, "height": 750.0, "hud_obstacles": obstacles}
		var card_obstacles: Array = []
		var cap_union := Rect2()
		var payload_context := {"combat_phase_active": true, "hud_obstacles": obstacles}
		for obstacle in obstacles:
			var id := str(obstacle.id)
			if id.begins_with("boss_card_"):
				card_obstacles.append(obstacle)
				_expect(Rect2(0.0, 0.0, 1334.0, 750.0).encloses(obstacle.rect), "%s: %s bumper inside the field" % [label, id])
			elif id.begins_with("boss_tray_cap"):
				var cap_rect: Rect2 = obstacle.rect
				cap_union = cap_rect if not cap_union.has_area() else cap_union.merge(cap_rect)
		_expect(card_obstacles.size() == expected, "%s: bumper list carries all %d cards (%d)" % [label, expected, card_obstacles.size()])
		# 3장째 이후 카드마다 오른쪽에서 왼쪽으로 공을 쏘아 실제 충돌 검출기가 그 카드를 맞힌다.
		for index in range(2, card_obstacles.size()):
			var obstacle: Dictionary = card_obstacles[index]
			var rect: Rect2 = obstacle.rect
			var position := Vector2(rect.end.x + 6.0, rect.get_center().y)
			var event := Detector.new().check_hud_obstacles(position, Vector2(-20.0, 0.0), 28.6, ball_context)
			_expect(str(event.get("obstacle_id", "")) == str(obstacle.id), "%s: card %d is hit by the actual detector (%s)" % [label, index + 1, str(event.get("obstacle_id", "none"))])
		# 실제 payload 경로: 보스가 친 공은 아무 카드도 준비시키지 못하고, 플레이어가 친 공은 맞은 카드의 쿨만 비운다.
		for obstacle in card_obstacles:
			var skill_id := str(obstacle.skill_id)
			var ignored: Dictionary = Payload.new().resolve(str(obstacle.id), "boss", payload_context, {"registry": registry})
			_expect((ignored.applied as Array).is_empty(), "%s: boss return cannot ready %s" % [label, skill_id])
			var applied: Dictionary = Payload.new().resolve(str(obstacle.id), "player", payload_context, {"registry": registry})
			if GATED.has(skill_id):
				_expect((applied.applied as Array).is_empty(), "%s: %s stays locked before its score event" % [label, skill_id])
				var substate: Object = state.get(GATED[skill_id][0])
				substate.set(GATED[skill_id][1], true)
				applied = Payload.new().resolve(str(obstacle.id), "player", payload_context, {"registry": registry})
			_expect(applied.applied == ["boss_skill:" + skill_id], "%s: player hit readies %s via the real payload (%s)" % [label, skill_id, str(applied.applied)])
			var remaining := _cooldown_remaining(state, stage, spec, skill_id)
			_expect(remaining <= 0.0, "%s: %s cooldown is cleared after the payload (%.2f)" % [label, skill_id, remaining])
		_expect(not state.reset_slot_cooldown("missing_card"), "%s: unknown card has no side effect" % label)
		# 트레이 캡은 실제 트레이(카드 전체)를 감싼다: 캡 합집합의 세로 범위가 마지막 카드까지 닿는다.
		if not card_obstacles.is_empty() and cap_union.has_area():
			var last_rect: Rect2 = card_obstacles[card_obstacles.size() - 1].rect
			_expect(cap_union.end.y >= last_rect.end.y - 1.0, "%s: tray cap reaches the last card (cap end %.1f, card end %.1f)" % [label, cap_union.end.y, last_rect.end.y])
		print("PW10_CARD_COLLIDER stage=", stage, " variant=", variant, " cards=", card_obstacles.size(), " cap=", cap_union)
	_expect(Obstacles.new().build_obstacles(760.0, 750.0, {}).is_empty(), "stage %d: mobile has no HUD bumpers" % stage)


func _cooldown_remaining(state: Object, stage: int, spec: Dictionary, skill_id: String) -> float:
	for skill: Dictionary in state.get_hud_context(null, {"current_stage": stage}).get(spec.skills_key, []):
		if str(skill.get("id", "")) == skill_id:
			return float(skill.get("cooldown_remaining", 0.0))
	return INF


# 원숭의 숲: 같은 2층 필러 드로어가 원숭이 레일(포도대장 트레이 + 원숭이 2스킬)을 게시한다. 표시 rect 를 20px 옮기면
# 캐시 키(렌더러 hud_obstacle_rects 해시)가 바뀌어 장애물이 따라오고, 조우가 풀리면 청린귀 카드 3장으로 돌아온다.
func _verify_monkey_forest() -> void:
	var owner := HudOwner.new()
	var registry := Fixture.Registry.new()
	var flow := FlowOwner.new()
	var state: Object = load("res://scripts/tower_ascent/tower_monkey_combat_state.gd").new()
	var renderer: Object = load("res://scripts/tower_ascent/tower_monkey_skill_hud_renderer.gd").new()
	registry.modules["tower_ascent_flow_owner"] = flow
	registry.modules["tower_monkey_combat_state"] = state
	registry.modules["tower_monkey_skill_hud_renderer"] = renderer
	registry.modules["stage2_boss_skill_state"] = load(STAGES[2].state[1]).new()
	registry.modules["stage2_boss_skill_hud_renderer"] = load(STAGES[2].renderer[1]).new()
	registry.modules["stage2_pillar_scene_drawer"] = load(STAGES[2].drawer[1]).new()
	registry.modules["stage1_pillar_scene_drawer"] = Stage1Pillar.new()
	owner.set("gameplay_modules", registry)
	owner.set("current_stage", 2)
	owner.set("playfield_width", 1334.0)
	var context_builder := Context.new()
	var cards: Array = context_builder.build(owner, 1334.0, 750.0).get("boss_cards", [])
	_expect(cards.size() == 2, "monkey forest: both monkey cards publish a physical rect (%d)" % cards.size())
	var ids: Array = []
	for card in cards:
		ids.append(str(card.skill_id))
	_expect(ids == ["monkey_banana_slice", "monkey_wild_roar"], "monkey forest: card identities are the monkey skills (%s)" % str(ids))
	if cards.size() != 2:
		return
	var first: Rect2 = cards[0].rect
	# 14e5824ee5 reserves screen space above/below the field. Renderers publish
	# screen rectangles; the collision context converts them back to field units.
	var layout: Dictionary = View.new().build_game_layout(Vector2(1334, 750), 1334.0, 750.0)
	var scale: float = layout.render_scale
	var moved := {}
	for card in cards:
		moved[str(card.skill_id)] = (card.rect as Rect2).grow_individual(0.0, -20.0, 0.0, 20.0)
	var displayed := {}
	for id: String in moved:
		var field_rect: Rect2 = moved[id]
		displayed[id] = Rect2(field_rect.position * scale + layout.game_offset, field_rect.size * scale)
	renderer.set("hud_obstacle_rects", displayed)
	var rebuilt: Array = context_builder.build(owner, 1334.0, 750.0).get("boss_cards", [])
	var rebuilt_y: float = (rebuilt[0].rect as Rect2).position.y if not rebuilt.is_empty() else -1.0
	_expect(rebuilt.size() == 2 and is_equal_approx(rebuilt_y, first.position.y + 20.0), "monkey forest: moving the displayed rect rebuilds the bumper list (%.1f -> %.1f)" % [first.position.y, rebuilt_y])
	var obstacles := Obstacles.new().build_obstacles(1334.0, 750.0, context_builder.build(owner, 1334.0, 750.0))
	var payload_context := {"combat_phase_active": true, "hud_obstacles": obstacles}
	var count := 0
	for obstacle in obstacles:
		if not str(obstacle.id).begins_with("boss_card_"):
			continue
		count += 1
		_expect(is_equal_approx((obstacle.rect as Rect2).position.y, (moved[str(obstacle.skill_id)] as Rect2).position.y), "monkey forest: bumper %s follows the moved display rect" % str(obstacle.skill_id))
		var applied: Dictionary = Payload.new().resolve(str(obstacle.id), "player", payload_context, {"registry": registry})
		_expect(applied.applied == ["boss_skill:" + str(obstacle.skill_id)], "monkey forest: player hit readies %s (%s)" % [str(obstacle.skill_id), str(applied.applied)])
	_expect(count == 2, "monkey forest: bumper list carries both cards (%d)" % count)
	_expect(state.banana_cooldown_remaining_frames <= 0.0 and state.roar_cooldown_remaining_frames <= 0.0, "monkey forest: both monkey cooldowns cleared")
	for id: String in displayed:
		var rect: Rect2 = displayed[id]
		displayed[id] = Rect2(rect.position - Vector2(0, 20) * scale, rect.size)
	renderer.set("hud_obstacle_rects", displayed)
	var restored: Array = context_builder.build(owner, 1334.0, 750.0).get("boss_cards", [])
	_expect(restored.size() == 2 and (restored[0].rect as Rect2).is_equal_approx(first), "monkey forest: reverse display movement restores the original field collider")
	# 조우 해제(같은 owner·같은 폭): 청린귀 레일 3장으로 돌아온다 → 조우 식별자가 캐시 키에 있다.
	flow.encounter_id = ""
	var legacy: Array = context_builder.build(owner, 1334.0, 750.0).get("boss_cards", [])
	_expect(legacy.size() == 3, "leaving the monkey forest rebuilds the cheongringwi rail (%d)" % legacy.size())
	print("PW10_CARD_COLLIDER monkey_forest cards=", count, " first_y=", first.position.y)


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
