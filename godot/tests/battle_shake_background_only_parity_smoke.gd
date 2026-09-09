extends SceneTree

# 원본 파리티: 화면 흔들림은 배경만 움직이고 플레이어·보스·공은 제자리에 남는다.
# `pingfighter.py:30195` 는 `SCREEN.blit(CURRENT_BG, (shake_x, shake_y))` 로 배경만
# 밀고, `:30298` `SCREEN.blit(player_surface, PLAYER)` · `:30320` 보스 · `:30326` 공은
# 오프셋 없이 그린다. 그 상대 운동이 흔들림을 읽히게 만든다.
#
# Godot 은 플레이필드 변환 하나로 배경까지 포함해 전부 +shake 로 민 뒤, 액터가
# 더해 쓰는 `context["shake_offset"]` 에 -shake 를 실어 액터만 상쇄한다. 이 씰은
# 두 값이 **같은 저장 surface 값**에서 파생돼 정확히 상쇄되는지를 봉인한다.

const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var drawer := BattleSceneDrawer.new()

	var shake := Vector2(9.0, -5.0)
	var game_offset := Vector2(630.0, 248.0)
	var render_scale := 1.66
	var surface := {
		"width": 760.0,
		"height": 750.0,
		"render_scale": render_scale,
		"game_offset": game_offset,
		"shake_offset": shake,
	}

	var transform_state: Dictionary = drawer._resolve_playfield_transform(surface)
	var origin: Vector2 = transform_state.get("origin", Vector2.ZERO)
	_expect(
		origin.is_equal_approx(game_offset + shake * render_scale),
		"playfield transform should still shake the background by +shake * render_scale"
	)

	var counter: Vector2 = BattleSceneDrawer.resolve_actor_counter_shake(surface)
	_expect(
		counter.is_equal_approx(-shake),
		"actor context shake must be the exact negation of the transform shake"
	)

	# 액터 렌더러는 이 값을 게임 좌표에 더한다. 변환이 다시 render_scale 을 곱하므로
	# 화면상 최종 이동량은 0 이어야 한다.
	var actor_screen_shift: Vector2 = (shake + counter) * render_scale
	_expect(
		actor_screen_shift.is_equal_approx(Vector2.ZERO),
		"an actor drawn at +counter inside the shaken transform must land at zero screen shift"
	)
	# 반면 셰이크를 무시하는 배경은 화면상 실제로 움직여야 한다.
	var background_screen_shift: Vector2 = shake * render_scale
	_expect(
		background_screen_shift.length() > 1.0,
		"the background must still move on screen, otherwise nothing shakes at all"
	)

	# 셰이크가 없는 프레임은 액터 보정도 0 이어야 한다(항등).
	var idle_surface := surface.duplicate()
	idle_surface["shake_offset"] = Vector2.ZERO
	_expect(
		BattleSceneDrawer.resolve_actor_counter_shake(idle_surface) == Vector2.ZERO,
		"a frame without shake must not offset the actors"
	)
	_expect(
		(drawer._resolve_playfield_transform(idle_surface).get("origin", Vector2.ONE) as Vector2).is_equal_approx(game_offset),
		"a frame without shake must leave the playfield origin at the game offset"
	)

	# 결손 키 폴백: surface 에 셰이크가 없으면 두 경로 모두 0 으로 떨어져야 한다.
	var bare_surface := {"render_scale": 1.0, "game_offset": game_offset}
	_expect(
		BattleSceneDrawer.resolve_actor_counter_shake(bare_surface) == Vector2.ZERO,
		"a surface without a shake key must not offset the actors"
	)

	if _failures.is_empty():
		print("battle_shake_background_only_parity_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
