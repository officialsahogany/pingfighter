extends SceneTree

const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Context := preload("res://scripts/hud/battle_hud_obstacle_context.gd")
const Obstacles := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Payload := preload("res://scripts/ball/hud_obstacle_payload_resolver.gd")
const State := preload("res://scripts/stages/stage4/stage4_ponk_skill_state.gd")
const Cards := preload("res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd")
const Pillar := preload("res://scripts/stages/stage4/stage4_pillar_scene_drawer.gd")
const AiBuilder := preload("res://scripts/core/battle_update_boss_ai_context_builder.gd")
var _failed := false

class HudOwner extends Fixture.SelectionOwner:
	var gameplay_modules: Object

func _init() -> void:
	var owner := HudOwner.new()
	var registry := Fixture.Registry.new()
	var state := State.new()
	registry.modules["stage4_ponk_skill_state"] = state
	registry.modules["stage4_ponk_boss_skill_hud_renderer"] = Cards.new()
	registry.modules["stage4_pillar_scene_drawer"] = Pillar.new()
	owner.set("gameplay_modules", registry)
	owner.set("current_stage", 4)
	owner.set("playfield_width", 1334.0)
	var context_builder := Context.new()
	for variant in ["ponk"]:
		owner.set("stage_boss_variant", variant)
		state.reset()
		_expect(not state.reset_slot_cooldown("illusion_ripple"), "locked illusion cannot be unlocked by a bumper")
		state.illusion_unlocked = true
		state.illusion_cooldown_seconds = 70.0
		var context := context_builder.build(owner, 1334.0, 750.0)
		var expected := 3
		var cards: Array = context.get("boss_cards", [])
		_expect(cards.size() == expected, "production HUD publishes " + variant + " card identities")
		var obstacles := Obstacles.new().build_obstacles(1334.0, 750.0, context)
		var count := 0
		for obstacle in obstacles:
			if not str(obstacle.id).begins_with("boss_card_"):
				continue
			count += 1
			_expect(Rect2(0.0, 0.0, 1334.0, 750.0).encloses(obstacle.rect), "card bumper inside field")
			_expect(obstacle.rect.size.x >= 30.0 and obstacle.rect.size.y >= 12.0, "wide cards retain shared field-relative size without pillars")
			var payload_context := {"combat_phase_active": true, "hud_obstacles": obstacles}
			var ignored := Payload.new().resolve(obstacle.id, "boss", payload_context, {"registry": registry})
			_expect(ignored.applied.is_empty(), "boss return cannot ready its own card")
			var applied := Payload.new().resolve(obstacle.id, "player", payload_context, {"registry": registry})
			_expect(applied.applied == ["boss_skill:" + str(obstacle.skill_id)], "player hit readies selected Stage 4 skill")
		_expect(state.magnetic_cooldown_seconds == 0.0 and state.meditation_cooldown_seconds == 0.0 and state.illusion_cooldown_seconds == 0.0, "selected real cooldowns are ready")
		_expect(not state.magnetic_active and not state.meditation_active and not state.illusion_active, "bumper does not bypass production activation triggers")
		_expect(count == expected, "all visible cards have physical rectangles")
		_expect(not state.reset_slot_cooldown("missing"), "unknown card has no side effect")
		var ai := AiBuilder.new().build_context(owner, registry)
		_expect(is_equal_approx(float(ai.width), 1334.0), "prediction wall follows wide owner")
		_expect(ai.has("boss_rope_left") and ai.has("boss_rope_right"), "Stage 4 boss rope clamps retained")
		print("PW9_STAGE4_HUD variant=", variant, " cards=", count, " rope=", ai.get("boss_rope_left"), ",", ai.get("boss_rope_right"))
	_expect(Obstacles.new().build_obstacles(760.0, 750.0, {}).is_empty(), "mobile has no HUD bumpers")
	state.reset()
	owner.gameplay_modules = null
	if not _failed:
		print("stage4_wide_hud_smoke: ok")
	quit(1 if _failed else 0)

func _expect(ok: bool, message: String) -> void:
	if not ok:
		_failed = true
		push_error(message)
