extends SceneTree

const Support := preload("res://tests/wall_leap_test_support.gd")
const Stage1PlayerSpriteRenderer := preload("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")

const WALK_LEFT_PATH := "res://assets/sprites/characters/viper/serin_rear_run_left_p2p_v1_4x2_160.png"
const WALK_RIGHT_PATH := "res://assets/sprites/characters/viper/serin_rear_run_right_p2p_v1_4x2_160.png"
# 좌클릭 검기 = 칼 휘두르기 시트(2026-09-20 사용자 지적: 발차기가 아니라 칼). 발차기
# 시트는 폴백/기본 타격 전용이라 라우터가 그쪽으로 새면 RED 여야 한다.
const ATTACK_LEFT_PATH := "res://assets/sprites/characters/viper/serin_rear_slash_left_p2p_v1_4x2_160.png"
const ATTACK_RIGHT_PATH := "res://assets/sprites/characters/viper/serin_rear_slash_right_p2p_v1_4x2_160.png"
const KICK_LEFT_PATH := "res://assets/sprites/characters/viper/serin_rear_attack_left_kick_p2p_v2_4x4_160.png"
const KICK_RIGHT_PATH := "res://assets/sprites/characters/viper/serin_rear_attack_right_kick_p2p_v2_4x4_160.png"
const BLADE_TRAIL_PATH := "res://assets/sprites/characters/viper/air_blade/viper_air_blade_trail_imagegen_v1.png"
const BLADE_BURST_PATH := "res://assets/sprites/characters/viper/air_blade/viper_air_blade_slash_burst_imagegen_v1.png"

var _support := Support.new()
var _renderer := Stage1PlayerSpriteRenderer.new()
var _failures: Array[String] = []
var _walk_left: Texture2D
var _walk_right: Texture2D
var _attack_left: Texture2D
var _attack_right: Texture2D
var _kick_left: Texture2D
var _kick_right: Texture2D


func _init() -> void:
	_load_actor_sheets()
	_verify_runtime_prewarm_contract()
	_verify_walk_direction_and_idle_latch()
	_verify_walk_cycle_advances_with_travel()
	_verify_slash_sheet_and_blade_direction(-1)
	_verify_slash_sheet_and_blade_direction(1)
	_finish()


func _load_actor_sheets() -> void:
	_walk_left = load(WALK_LEFT_PATH) as Texture2D
	_walk_right = load(WALK_RIGHT_PATH) as Texture2D
	_attack_left = load(ATTACK_LEFT_PATH) as Texture2D
	_attack_right = load(ATTACK_RIGHT_PATH) as Texture2D
	_kick_left = load(KICK_LEFT_PATH) as Texture2D
	_kick_right = load(KICK_RIGHT_PATH) as Texture2D
	_expect(_walk_left != null and _walk_right != null, "both authored Viper walk sheets must load")
	_expect(_attack_left != null and _attack_right != null, "both authored Viper sword-swing sheets must load")
	_expect(_kick_left != null and _kick_right != null, "both authored Viper kick (basic hit) sheets must load")
	_expect(_attack_left != _kick_left and _attack_right != _kick_right, "픽스처 무효: 칼 시트와 발차기 시트가 같은 리소스다")


func _verify_runtime_prewarm_contract() -> void:
	var fixture: Dictionary = _support.make_fixture()
	fixture["runtime"].prewarm_assets()
	for path in [ATTACK_LEFT_PATH, ATTACK_RIGHT_PATH, KICK_LEFT_PATH, KICK_RIGHT_PATH, BLADE_TRAIL_PATH, BLADE_BURST_PATH]:
		_expect(ResourceLoader.has_cached(path), "runtime prewarm must cache %s before first visible use" % path)


func _verify_walk_direction_and_idle_latch() -> void:
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)

	_support.route_once(fixture, {"direction": -1.0})
	var left_context: Dictionary = fixture["runtime"].get_actor_draw_context()
	_expect(int(left_context.get("player_walk_direction", 0)) == -1, "left infiltration input must select the authored left-facing walk sheet")
	_expect(float(left_context.get("player_speed", 0.0)) < -0.2, "left infiltration input must advertise active leftward actor motion")
	var left_resolved := _resolve(left_context, true)
	_expect(left_resolved.get("texture", null) == _walk_left, "the production Stage1 sprite router must resolve the left walk sheet")
	_expect(not bool(left_resolved.get("flip_h", true)), "left movement must use its authored sheet without mirroring")

	_support.route_once(fixture, {})
	var idle_latch: Dictionary = fixture["runtime"].get_actor_draw_context()
	_expect(int(idle_latch.get("player_walk_direction", 0)) == -1, "no-input infiltration must retain the last facing latch")
	_expect(is_zero_approx(float(idle_latch.get("player_speed", 1.0))), "no-input infiltration must stop walk animation while preserving facing")

	_support.route_once(fixture, {"direction": 1.0})
	var right_context: Dictionary = fixture["runtime"].get_actor_draw_context()
	_expect(int(right_context.get("player_walk_direction", 0)) == 1, "right infiltration input must select the authored right-facing walk sheet")
	_expect(float(right_context.get("player_speed", 0.0)) > 0.2, "right infiltration input must advertise active rightward actor motion")
	var right_resolved := _resolve(right_context, true)
	_expect(right_resolved.get("texture", null) == _walk_right, "the production Stage1 sprite router must resolve the right walk sheet")
	_expect(not bool(right_resolved.get("flip_h", true)), "right movement must use its authored sheet without mirroring")


func _verify_walk_cycle_advances_with_travel() -> void:
	# 잠입 중 좌우 이동: 배틀 player_speed 는 0 으로 보고되어 공용 오도미터가 서므로
	# 이 런타임이 이동 거리로 걷기 프레임을 굴려야 한다(2026-09-20 "정지 상태로 미끄러짐").
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	var frames_seen := {}
	for index in range(40):
		_support.route_once(fixture, {"direction": -1.0})
		frames_seen[int(fixture["runtime"].get_actor_draw_context().get("player_sprite_frame", -1))] = true
	_expect(frames_seen.size() >= 4, "40 frames of leftward infiltration travel must cycle through at least 4 walk frames, saw %s" % [frames_seen.keys()])
	_expect(not frames_seen.has(-1), "infiltration walk must publish player_sprite_frame")
	_support.route_once(fixture, {})
	_expect(int(fixture["runtime"].get_actor_draw_context().get("player_sprite_frame", -1)) == 0, "stopping must reset the infiltration walk cycle to frame 0")
	# 벽에 막혀 실제 이동이 0 이면 프레임도 멈춘다(제자리 걸음 금지).
	var pinned: Dictionary = _support.make_fixture()
	_support.enter(pinned)
	_support.advance_to_infiltrating(pinned)
	for index in range(400):
		_support.route_once(pinned, {"direction": -1.0})
	var wall_frame := int(pinned["runtime"].get_actor_draw_context().get("player_sprite_frame", -1))
	for index in range(10):
		_support.route_once(pinned, {"direction": -1.0})
	_expect(is_zero_approx(float(pinned["runtime"].wall_leap_state.current_pos.x)), "픽스처 무효: 400 프레임 좌이동 뒤에도 왼쪽 벽에 닿지 않았다")
	_expect(int(pinned["runtime"].get_actor_draw_context().get("player_sprite_frame", -1)) == wall_frame, "pressing into the wall with zero travel must not advance the walk cycle")


func _verify_slash_sheet_and_blade_direction(direction: int) -> void:
	var fixture: Dictionary = _support.make_fixture()
	_support.enter(fixture)
	_support.advance_to_infiltrating(fixture)
	_support.route_once(fixture, {"direction": float(direction)})
	_support.route_once(fixture, {})
	_support.route_once(fixture, {"mouse_left_pressed": true, "mouse_left_just_pressed": true})

	var windup_context: Dictionary = fixture["runtime"].get_actor_draw_context()
	_expect(bool(windup_context.get("player_hit_active", false)), "SLASH must expose the shared directional attack-sheet route")
	_expect(int(windup_context.get("player_hit_side", 0)) == direction, "sword swing side must equal the latched movement facing")
	var windup_resolved := _resolve(windup_context, false)
	var expected_attack: Texture2D = _attack_left if direction < 0 else _attack_right
	_expect(str(windup_context.get("player_hit_variant", "")) == "viper_slash", "SLASH must flag the sword-swing variant so the router leaves the kick sheet")
	_expect(windup_resolved.get("texture", null) == expected_attack, "Stage1 sprite router must resolve the matching authored sword-swing sheet")
	_expect(windup_resolved.get("texture", null) != (_kick_left if direction < 0 else _kick_right), "SLASH must not draw the basic-hit kick sheet")
	_expect(not bool(windup_resolved.get("flip_h", true)), "sword swing must not mirror the opposite attack sheet")

	_support.advance_frames(fixture, 6)
	var impact_context: Dictionary = fixture["runtime"].get_actor_draw_context()
	var impact_snapshot: Dictionary = fixture["runtime"].get_snapshot()
	var impact_resolved := _resolve(impact_context, false)
	_expect(int(impact_context.get("player_hit_frame", -1)) == 3, "impact must occur on authored sword-swing frame 3")
	_expect(impact_resolved.get("texture", null) == expected_attack, "impact frame must remain on the matching directional attack sheet")
	_expect((impact_resolved.get("region", Rect2()) as Rect2).position == Vector2(480.0, 0.0), "frame 3 must slice cell 3 of the 4x2 160px sheet")
	_expect(str(impact_snapshot.get("wall_leap_raid_state", "")) == "blade_flight", "impact frame must hand off to BLADE_FLIGHT")
	_expect(int(impact_snapshot.get("wall_leap_raid_blade_direction", 0)) == direction, "blade direction must equal the sword-sheet direction")
	var blade_pos: Vector2 = impact_snapshot.get("wall_leap_raid_blade_pos", Vector2.ZERO)
	var blade_origin_x := float(impact_snapshot.get("wall_leap_raid_blade_origin_player_center_x", 0.0))
	_expect(signf(blade_pos.x - blade_origin_x) == float(direction), "blade must spawn on the forward side of the latched swing")
	_expect(is_equal_approx(float(impact_context.get("viper_wall_leap_raid_visual_y_offset", -1.0)), 93.0), "infiltration presentation must keep the 160px actor sheet inside the playfield")
	_expect(is_equal_approx(blade_pos.y, 127.0), "blade wave must leave from the authored frame-3 sword-hand lane")


func _resolve(runtime_context: Dictionary, move_active: bool) -> Dictionary:
	var context := {
		"selected_character_type": "viper",
		"player_walk_left_texture": _walk_left,
		"player_walk_right_texture": _walk_right,
		"player_attack_left_sheet": _kick_left,
		"player_attack_right_sheet": _kick_right,
		"viper_slash_left_sheet": _attack_left,
		"viper_slash_right_sheet": _attack_right,
		"has_viper_slash_sheet": true,
		"player_directional_walk_cell_width": 160.0,
		"player_directional_walk_cell_height": 160.0,
		"player_directional_walk_grid_cols": 4,
		"player_directional_walk_frame_count": 8,
		"player_directional_attack_cell_width": 160.0,
		"player_directional_attack_cell_height": 160.0,
		"player_directional_attack_grid_cols": 4,
		"player_directional_attack_grid_rows": 2,
	}
	context.merge(runtime_context, true)
	return _renderer.resolve_current_sprite(
		context,
		Rect2(Vector2.ZERO, Vector2(160.0, 160.0)),
		move_active,
		Vector2.ZERO,
		Vector2(155.0, 50.0),
		Vector2.ZERO
	)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("wall_leap_facing_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
