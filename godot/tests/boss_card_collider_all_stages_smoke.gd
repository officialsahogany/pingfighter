extends SceneTree

# 보스 스킬카드 HUD 범퍼 전 층 게시(실플레이 7차, 2026-09-16): 2·5·6·7층은 카드 rect 를 게시하지 않아
# 기본 크기 트레이 캡만 남았고, 3장째부터 공이 지나갔다. 이제 1·3·4층과 같은 계약으로 층 필러 드로어가
# 그리기와 같은 hud_context 로 카드 1~N 장 전부를 게시하고(표시 rect = 충돌 rect), 트레이 캡은 실제
# 트레이를 따른다. 층·변형마다 3장째 이후 카드에 실제 충돌 검출기로 공을 쏘아 이벤트를 판정한다.

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Context := preload("res://scripts/hud/battle_hud_obstacle_context.gd")
const Obstacles := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Detector := preload("res://scripts/ball/ball_motion_collision_detector.gd")
const Stage1Pillar := preload("res://scripts/stages/stage1/stage1_pillar_scene_drawer.gd")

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


func _init() -> void:
	for stage in STAGES.keys():
		_verify_stage(int(stage), STAGES[stage])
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
		# 트레이 캡은 실제 트레이(카드 전체)를 감싼다: 캡 합집합의 세로 범위가 마지막 카드까지 닿는다.
		if not card_obstacles.is_empty() and cap_union.has_area():
			var last_rect: Rect2 = card_obstacles[card_obstacles.size() - 1].rect
			_expect(cap_union.end.y >= last_rect.end.y - 1.0, "%s: tray cap reaches the last card (cap end %.1f, card end %.1f)" % [label, cap_union.end.y, last_rect.end.y])
		print("PW10_CARD_COLLIDER stage=", stage, " variant=", variant, " cards=", card_obstacles.size(), " cap=", cap_union)
	_expect(Obstacles.new().build_obstacles(760.0, 750.0, {}).is_empty(), "stage %d: mobile has no HUD bumpers" % stage)


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
