extends SceneTree

# 바나나 미끄럼 × HUD 구슬 로프(피드백26-6, 2026-09-16): 풀블리드에서 바나나를 밟고 미끄러진 패들이
# 기력구슬/활주구슬 뒤로 넘어가 갇히던 결함. 미끄럼도 조작 이동과 같은 로프 경계(player_rope_left/right,
# 효과 컨텍스트가 조작 config 빌더의 로프 컨텍스트에서 읽는다)에서 멈추고 반대 방향으로 튕겨 되돌아온다.
# 760(로프 없음)은 전장 경계만 그대로. 원숭이 바나나 착지 목표 x 도 전장 폭을 따른다(옛 30..730 고정).

const BananaEvent := preload("res://scripts/stages/stage2/stage2_monkey_banana_event.gd")
const OwnerContext := preload("res://scripts/core/battle_update_effects_owner_context_builder.gd")
const ConfigBuilder := preload("res://scripts/core/battle_scene_player_control_config_builder.gd")
const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const RopeContext := preload("res://scripts/hud/hud_rope_context.gd")
const MonkeyState := preload("res://scripts/tower_ascent/tower_monkey_combat_state.gd")

var _failures: Array[String] = []


class Owner extends Fixture.SelectionOwner:
	var gameplay_modules: Object


func _init() -> void:
	_slip_bounces_off_left_orb()
	_slip_bounces_off_right_orb()
	_slip_bounces_on_inactive_warp_gate_path()
	_legacy_without_ropes_keeps_field_clamp()
	_effects_context_carries_rope_bounds()
	_banana_target_follows_width()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("stage2_banana_slip_orb_bounce_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _context(width: float, player_x: float, rope_left: float = -INF, rope_right: float = INF) -> Dictionary:
	var context := {
		"current_stage": 2, "width": width, "height": 750.0, "play_left": 0.0, "play_right": width,
		"player_pos": Vector2(player_x, 688.0), "player_paddle_size": Vector2(155.0, 50.0),
		"dash_snapshot": {"active": false, "direction": 0}, "special_gauge": 0.0,
	}
	if rope_left > -INF:
		context["player_rope_left"] = rope_left
	if rope_right < INF:
		context["player_rope_right"] = rope_right
	return context


func _slipping_event(direction: int, width: float) -> BananaEvent:
	var event := BananaEvent.new()
	event.reset()
	event.field_width = width
	event.player_slip_active = true
	event.player_slip_timer = 0.0
	event.player_slip_duration = 1.0
	event.player_slip_speed = 12.0
	event.player_slip_direction = direction
	return event


func _slip_bounces_off_left_orb() -> void:
	var event := _slipping_event(-1, 1334.0)
	# 기력구슬 앞 경계 250: 왼쪽으로 미끄러지던 패들(x 255)은 경계에서 멈추고 오른쪽으로 튕긴다.
	var result: Dictionary = event._build_player_slip_result(1.0 / 60.0, _context(1334.0, 255.0, 250.0, 1100.0), {})
	var pos: Vector2 = result.get("player_pos", Vector2.ZERO)
	_expect(is_equal_approx(pos.x, 250.0), "slip stops at the gauge-orb rope (%.1f)" % pos.x)
	_expect(event.player_slip_direction == 1, "slip direction flips to the right after the bounce")
	# 다음 틱은 오른쪽으로 계속 미끄러진다.
	var next: Dictionary = event._build_player_slip_result(1.0 / 60.0, _context(1334.0, pos.x, 250.0, 1100.0), {})
	_expect((next.get("player_pos", Vector2.ZERO) as Vector2).x > 250.0, "bounced slip carries the paddle back into the field")


func _slip_bounces_off_right_orb() -> void:
	var event := _slipping_event(1, 1334.0)
	# 활주구슬 앞 경계 1100(오른쪽 가장자리): 패들 왼쪽 x 최대 = 1100 - 155 = 945.
	var result: Dictionary = event._build_player_slip_result(1.0 / 60.0, _context(1334.0, 942.0, 250.0, 1100.0), {})
	var pos: Vector2 = result.get("player_pos", Vector2.ZERO)
	_expect(is_equal_approx(pos.x, 945.0), "slip stops at the dash-orb rope (%.1f)" % pos.x)
	_expect(event.player_slip_direction == -1, "slip direction flips to the left after the bounce")


# 한미량(워프문 상태가 deps 에 있지만 비활성): 워프 경로도 같은 로프에서 튕긴다(가드 호출부 전수: clamp 분기 + 워프 분기).
class InactiveWarpGate extends RefCounted:
	func wrap_player_position(player_pos: Vector2, paddle_size: Vector2, special_gauge: float, _deps: Dictionary = {}) -> Dictionary:
		player_pos.x = clampf(player_pos.x, 0.0, 1334.0 - paddle_size.x)
		return {"player_pos": player_pos, "special_gauge": special_gauge, "wrapped": false}


func _slip_bounces_on_inactive_warp_gate_path() -> void:
	var event := _slipping_event(-1, 1334.0)
	var result: Dictionary = event._build_player_slip_result(1.0 / 60.0, _context(1334.0, 255.0, 250.0, 1100.0), {"smasher_warp_gate_state": InactiveWarpGate.new()})
	var pos: Vector2 = result.get("player_pos", Vector2.ZERO)
	_expect(is_equal_approx(pos.x, 250.0) and event.player_slip_direction == 1, "inactive warp-gate path also bounces at the gauge-orb rope (%.1f)" % pos.x)


func _legacy_without_ropes_keeps_field_clamp() -> void:
	var event := _slipping_event(-1, 760.0)
	var result: Dictionary = event._build_player_slip_result(1.0 / 60.0, _context(760.0, 5.0), {})
	var pos: Vector2 = result.get("player_pos", Vector2.ZERO)
	_expect(is_zero_approx(pos.x), "760 without ropes clamps to the field edge (%.1f)" % pos.x)
	_expect(event.player_slip_direction == -1, "760 slip keeps its direction at the field edge")


func _effects_context_carries_rope_bounds() -> void:
	var owner := Owner.new()
	var registry := Fixture.Registry.new()
	owner.set("gameplay_modules", registry)
	owner.set("playfield_width", 1334.0)
	owner.set("current_stage", 2)
	owner.set("player_paddle_width", 155.0)
	owner.set("player_paddle_height", 50.0)
	owner.set("player_pos", Vector2(600.0, 688.0))
	var builder := ConfigBuilder.new()
	registry.modules["battle_scene_player_control_config_builder"] = builder
	# 조작 config 가 먼저 로프를 계산한 뒤 효과 컨텍스트가 같은 경계를 읽는다.
	var config := {"paddle_width": 155.0, "paddle_height": 50.0}
	builder.rope_context.apply(config, owner, registry, false)
	var effects := OwnerContext.new().build_context(owner, registry, "smasher", {})
	_expect(effects.has("player_rope_left") and effects.has("player_rope_right"), "effects context publishes the rope bounds")
	_expect(is_equal_approx(float(effects.player_rope_left), float(config.player_rope_left)) and is_equal_approx(float(effects.player_rope_right), float(config.player_rope_right)), "effects rope bounds equal the control config bounds (%.1f..%.1f vs %.1f..%.1f)" % [float(effects.player_rope_left), float(effects.player_rope_right), float(config.player_rope_left), float(config.player_rope_right)])
	_expect(float(effects.player_rope_left) > 0.0 and float(effects.player_rope_right) < 1334.0, "wide bounds sit inside the field (orbs on both sides)")
	# 로프를 아직 만든 적 없으면(760/비풀블리드) ±INF.
	var fresh := RopeContext.new()
	var bounds: Vector2 = fresh.get_player_edge_bounds(155.0)
	_expect(bounds.x == -INF and bounds.y == INF, "unbuilt rope context reports unbounded edges")
	print("BANANA_SLIP_ROPES left=", effects.player_rope_left, " right=", effects.player_rope_right)


func _banana_target_follows_width() -> void:
	# 1334 폭에서 오른쪽 끝 플레이어를 노린 바나나는 옛 730 고정 클램프 대신 폭 - 30 까지 간다.
	var state := MonkeyState.new()
	state.reset()
	state.banana_preparing = true
	state.banana_windup_remaining_frames = 0.0
	var context := {"current_stage": 2, "width": 1334.0, "ball_active": true, "player_pos": Vector2(1150.0, 688.0), "player_paddle_size": Vector2(155.0, 50.0), "boss_pos": Vector2(617.0, 25.0)}
	state._update_banana_skill(1.0, context, {})
	_expect(not state.banana_field.bananas.is_empty(), "banana spawned on release")
	if not state.banana_field.bananas.is_empty():
		var target: Vector2 = state.banana_field.bananas[0].get("target", Vector2.ZERO)
		_expect(target.x > 730.0 and target.x <= 1304.0, "banana target x follows the wide field (%.1f)" % target.x)


func _expect(value: bool, label: String) -> void:
	if not value:
		_failures.append(label)
