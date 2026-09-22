extends SceneTree

# 스테이지5 묵현(쌍경전이 포탈·파경비 파편)과 단홍 FX 호스트의 폭 파생 기하 씰.
#
# 760 과 1334 두 폭에서
#   1. 상태의 포탈 x = width × [0.25, 0.75], 파편 x = width × [130, 380, 630] / 760
#   2. 실제 스폰된 파편·포탈 판정 rect 가 같은 식을 쓴다(공 충돌 leg 포함)
#   3. FX 호스트 클립/페인트 크기 = Vector2(width, 750), sync 시 폭 변경 반영
#   4. FX 호스트 경고 스탬프 중심 == 상태 판정 rect 중심 (그린 자리 = 맞는 자리)
# 을 확인하고, 1334 에서 옛 760 절대 좌표(x=190)에 포탈 판정이 남아 있지 않은
# 음성 leg 를 함께 둔다.

const MukhyeonState := preload("res://scripts/stages/stage5/stage5_mukhyeon_state.gd")
const MukhyeonFxHost := preload("res://scripts/stages/stage5/stage5_mukhyeon_fx_host.gd")
const DanhongFxHost := preload("res://scripts/stages/stage5/stage5_danhong_fx_host.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")

const WIDTHS := [760.0, 1334.0]
const AUTHORED_SHARD_X := [130.0, 380.0, 630.0]
const PORTAL_RATIO := [0.25, 0.75]

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	for width: float in WIDTHS:
		_verify_state_geometry(width)
		_verify_portal_collision(width)
	_verify_old_absolute_portal_is_gone_at_wide()
	await _verify_mukhyeon_host_clip_and_stamps()
	await _verify_danhong_host_clip()
	if _failures.is_empty():
		print("stage5_mukhyeon_wide_geometry_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _context(width: float) -> Dictionary:
	return {
		"current_stage": 5, "stage_boss_variant": "mukhyeon", "ball_active": true, "waiting_for_serve": false,
		"width": width, "height": 750.0,
		"player_pos": Vector2((width - 155.0) * 0.5, WidthPolicy.get_player_lane_y(width)), "player_paddle_size": Vector2(155.0, 50.0),
		"boss_pos": Vector2((width - 100.0) * 0.5, WidthPolicy.get_boss_lane_y(width)), "boss_paddle_size": Vector2(100.0, 40.0),
		"game_offset": Vector2.ZERO, "render_scale": 1.0,
	}


func _verify_state_geometry(width: float) -> void:
	var state: RefCounted = MukhyeonState.new()
	var context := _context(width)
	state.update(1.0 / 60.0, context)
	_expect(is_equal_approx(state.width(), width), "state.width() follows context width %.0f" % width)
	for index in range(2):
		_expect(is_equal_approx(state.portal_x(index) / width, float(PORTAL_RATIO[index])), "portal %d x ratio == %.2f at width %.0f" % [index, PORTAL_RATIO[index], width])
		_expect(is_equal_approx(MukhyeonState.portal_x_for(width, index), state.portal_x(index)), "static portal_x_for matches cached portal_x (%d, %.0f)" % [index, width])
		_expect(state.portal_rect(index).get_center().is_equal_approx(Vector2(state.portal_x(index), MukhyeonState.PORTAL_Y)), "portal rect %d centered on portal_x at width %.0f" % [index, width])
	for index in range(3):
		_expect(is_equal_approx(state.shard_x(index) / width, float(AUTHORED_SHARD_X[index]) / 760.0), "shard %d x ratio == %.0f/760 at width %.0f" % [index, AUTHORED_SHARD_X[index], width])
		_expect(is_equal_approx(MukhyeonState.shard_x_for(width, index), state.shard_x(index)), "static shard_x_for matches cached shard_x (%d, %.0f)" % [index, width])
	# Real shard spawn goes through the warning expiry in update(), not a helper.
	state.shard_warning = 0.01
	state.update(1.0 / 60.0, context)
	_expect(state.shards.size() == 3, "shard warning expiry spawns 3 shards at width %.0f" % width)
	for index in range(mini(3, state.shards.size())):
		var pos: Vector2 = state.shards[index]["pos"]
		_expect(is_equal_approx(pos.x, state.shard_x(index)) and is_equal_approx(pos.y, MukhyeonState.SHARD_SPAWN_Y), "spawned shard %d sits on shard_x at width %.0f" % [index, width])
	var draw: Dictionary = state.get_actor_draw_context().get("stage5_mukhyeon", {})
	_expect(is_equal_approx(float(draw.get("width", 0.0)), width), "draw context carries width %.0f" % width)
	var portal_xs: Array = draw.get("portal_x", [])
	var shard_xs: Array = draw.get("shard_x", [])
	_expect(portal_xs.size() == 2 and shard_xs.size() == 3, "draw context carries portal_x[2] / shard_x[3] at width %.0f" % width)
	for index in range(mini(2, portal_xs.size())):
		_expect(is_equal_approx(float(portal_xs[index]), state.portal_x(index)), "draw portal_x[%d] == judgement portal_x at width %.0f" % [index, width])
	for index in range(mini(3, shard_xs.size())):
		_expect(is_equal_approx(float(shard_xs[index]), state.shard_x(index)), "draw shard_x[%d] == judgement shard_x at width %.0f" % [index, width])


func _verify_portal_collision(width: float) -> void:
	var state: RefCounted = MukhyeonState.new()
	var context := _context(width)
	state.update(1.0 / 60.0, context)
	state.portal_remaining = MukhyeonState.PORTAL_DURATION
	var entry_x: float = state.portal_x(0)
	var hit: Dictionary = state.query_collision(Vector2(entry_x, 360.0), Vector2(entry_x, 260.0), Vector2(0.0, -10.0), 20.0)
	_expect(str(hit.get("event", "")) == "stage5_mukhyeon_portal", "rising ball through portal 0 is caught at width %.0f" % width)
	var exit_pos: Vector2 = hit.get("ball_pos", Vector2.ZERO)
	_expect(is_equal_approx(exit_pos.x, state.portal_x(1)), "portal 0 exits at portal 1 x (%.1f) at width %.0f" % [state.portal_x(1), width])
	_expect(is_equal_approx(exit_pos.x / width, 0.75), "portal exit x ratio == 0.75 at width %.0f" % width)
	# 사용자 2026-09-22: 출구는 반대 거울 아래(플레이어 쪽), 속도는 크기 유지·하강.
	_expect(exit_pos.y - 10.0 > MukhyeonState.PORTAL_Y + MukhyeonState.PORTAL_HALF.y, "portal exit sits below the opposite mirror glass (y=%.1f) at width %.0f" % [exit_pos.y, width])
	_expect((hit.get("ball_vel", Vector2.ZERO) as Vector2).is_equal_approx(Vector2(0.0, 10.0)), "portal exit velocity points down toward the player at width %.0f" % width)
	var miss: Dictionary = state.query_collision(Vector2(entry_x, 260.0), Vector2(entry_x, 360.0), Vector2(0.0, 10.0), 20.0)
	_expect(miss.is_empty(), "falling ball does not use the mirror at width %.0f" % width)


func _verify_old_absolute_portal_is_gone_at_wide() -> void:
	var state: RefCounted = MukhyeonState.new()
	state.update(1.0 / 60.0, _context(1334.0))
	state.portal_remaining = MukhyeonState.PORTAL_DURATION
	# 760 authored absolute x = 190 is 143 px left of the 1334 quarter point (333.5).
	var stale: Dictionary = state.query_collision(Vector2(190.0, 360.0), Vector2(190.0, 260.0), Vector2(0.0, -10.0), 20.0)
	_expect(stale.is_empty(), "1334 field has no portal judgement left at the 760 absolute x=190")
	var wide: Dictionary = state.query_collision(Vector2(333.5, 360.0), Vector2(333.5, 260.0), Vector2(0.0, -10.0), 20.0)
	_expect(str(wide.get("event", "")) == "stage5_mukhyeon_portal", "1334 field portal judgement sits at x=333.5")
	_expect(is_equal_approx((wide.get("ball_pos", Vector2.ZERO) as Vector2).x, 1000.5), "1334 field portal exit sits at x=1000.5")


func _verify_mukhyeon_host_clip_and_stamps() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var host: Node2D = MukhyeonFxHost.new()
	host.name = "MukhyeonBitmapFx"
	host.prewarm_node_pipeline()
	host.attach_to_canvas(canvas, false)
	await process_frame
	_expect(host.get_debug_state().clip_size == Vector2(760.0, 750.0), "boot clip is the 760 default before any sync")
	var state: RefCounted = MukhyeonState.new()
	for width: float in [760.0, 1334.0, 760.0]:
		var context := _context(width)
		state.update(1.0 / 60.0, context)
		state.portal_remaining = MukhyeonState.PORTAL_DURATION
		state.shard_warning = MukhyeonState.SHARD_WARNING
		context.merge(state.get_actor_draw_context(), true)
		host.sync_state(context, Vector2.ZERO)
		var debug: Dictionary = host.get_debug_state()
		_expect(host.visible, "host shows for an active mukhyeon context at width %.0f" % width)
		_expect(debug.clip_size == Vector2(width, 750.0), "clip size == (width, 750) at width %.0f, got %s" % [width, str(debug.clip_size)])
		_expect(debug.paint_size == Vector2(width, 750.0), "paint size == (width, 750) at width %.0f, got %s" % [width, str(debug.paint_size)])
		_expect(bool(debug.clip_contents), "clip_contents stays on at width %.0f" % width)
		_expect(is_equal_approx(float(debug.field_width), width), "paint layer field_width == %.0f" % width)
		var paint: Variant = host.get("_paint")
		for index in range(2):
			_expect(paint.portal_center(index).is_equal_approx(state.portal_rect(index).get_center()), "portal stamp %d center == judgement rect center at width %.0f" % [index, width])
		for index in range(3):
			_expect(paint.shard_warning_center(index).is_equal_approx(Vector2(state.shard_x(index), MukhyeonState.SHARD_SPAWN_Y)), "shard warning stamp %d == shard spawn column at width %.0f" % [index, width])
		# The stamp formula without the state arrays must agree with the state.
		paint.state = {}
		for index in range(2):
			_expect(paint.portal_center(index).is_equal_approx(Vector2(state.portal_x(index), MukhyeonState.PORTAL_Y)), "fallback portal stamp %d follows field_width %.0f" % [index, width])
		paint.state = context.get("stage5_mukhyeon", {})
	var wide_ctx := _context(1334.0)
	_expect(MukhyeonFxHost.field_size(wide_ctx) == Vector2(1334.0, 750.0), "static field_size reads context width")
	host.sync_state({"current_stage": 5, "stage_boss_variant": "mukhyeon", "ball_active": false}, Vector2.ZERO)
	_expect(not host.visible, "inactive context tears the host down")
	canvas.free()
	await process_frame


func _verify_danhong_host_clip() -> void:
	var canvas := Node2D.new()
	get_root().add_child(canvas)
	var host: Node2D = DanhongFxHost.new()
	host.name = "DanhongBitmapFx"
	host.prewarm_node_pipeline()
	host.attach_to_canvas(canvas, false)
	await process_frame
	for width: float in [760.0, 1334.0, 760.0]:
		host.sync_state({"stage_boss_variant": "danhong", "ball_active": true, "waiting_for_serve": false, "width": width, "height": 750.0, "stage5_danhong": {}}, Vector2.ZERO)
		var debug: Dictionary = host.get_debug_state()
		_expect(host.visible, "danhong host shows at width %.0f" % width)
		_expect(debug.clip_size == Vector2(width, 750.0), "danhong clip size == (width, 750) at width %.0f, got %s" % [width, str(debug.clip_size)])
		_expect(debug.paint_size == Vector2(width, 750.0), "danhong paint size == (width, 750) at width %.0f" % width)
	canvas.free()
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
