extends SceneTree

# 원본 파리티: 실전 프레임에서 화면 흔들림을 **더하는 쪽은 액터**다.
# `draw_objects()`(pingfighter.py:128034) 는 `:131046` 보스, `:133042`/`:133072`
# 플레이어, `:136056` 공, `:135698` 벽을 전부 `+ screen_shake_offset_x/y` 로 그리고,
# `draw_field()`(:162375) 의 스테이지 2 배경 `animated_bg_stage2.draw(SCREEN)`(:162547)
# 은 외부 오프셋을 받지 않는다. 지맥진동은 `draw_shaking_screen()`(:82978) 에서
# `screen_shake_offset = animated_bg_stage2.get_earthquake_offset()`(:83015) 로
# 바로 그 액터 오프셋이 된다.
#
# ⚠ `:30195` 의 "배경만 민다" 블록은 실전 프레임이 아니라
# `_render_stage_background_for_overlay()`(:30151) 오버레이 스냅샷 렌더러다.
# 그 경로를 근거로 액터를 고정하면(3a369fbea) 배경이 셰이크를 소비하지 않는
# 스테이지 2 지맥진동에서 화면 흔들림이 통째로 사라진다.
#
# 그래서 Godot 은 플레이필드 변환에 셰이크를 싣지 않고, 좌표에 shake_offset 을
# **더하는** 계약을 지키는 액터·공·이펙트 렌더러에 +shake 를 실어 보낸다.

const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const Stage2QuakeScreenShakeState := preload("res://scripts/stages/stage2/stage2_quake_screen_shake_state.gd")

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
		origin.is_equal_approx(game_offset),
		"the playfield transform must not carry the shake — the background stays put"
	)

	var draw_shake: Vector2 = BattleSceneDrawer.resolve_playfield_draw_shake(surface)
	_expect(
		draw_shake.is_equal_approx(shake),
		"the playfield draw shake handed to the renderers must be the un-negated shake"
	)

	# 액터 렌더러는 이 값을 게임 좌표에 더하고 변환이 render_scale 을 곱한다.
	# 화면상 실제 이동량이 1px 를 넘어야 흔들림으로 읽힌다.
	var actor_screen_shift: Vector2 = draw_shake * render_scale
	_expect(
		actor_screen_shift.is_equal_approx(shake * render_scale),
		"an actor drawn at +draw_shake must land at exactly shake * render_scale on screen"
	)
	_expect(
		actor_screen_shift.length() > 1.0,
		"the actors must actually move on screen, otherwise nothing shakes at all"
	)
	# 반증 레그: 셰이크를 변환에 실으면(구 계약) 배경도 같이 움직여 상대 운동이 0 이다.
	var background_screen_shift: Vector2 = origin - game_offset
	_expect(
		background_screen_shift == Vector2.ZERO,
		"a shake-ignoring stage background must stay at the game offset"
	)
	_expect(
		not (actor_screen_shift - background_screen_shift).is_equal_approx(Vector2.ZERO),
		"actor and background must not share the same screen shift, or the shake is invisible"
	)

	# 셰이크가 없는 프레임은 액터 오프셋도 0 이어야 한다(항등).
	var idle_surface := surface.duplicate()
	idle_surface["shake_offset"] = Vector2.ZERO
	_expect(
		BattleSceneDrawer.resolve_playfield_draw_shake(idle_surface) == Vector2.ZERO,
		"a frame without shake must not offset the actors"
	)
	_expect(
		(drawer._resolve_playfield_transform(idle_surface).get("origin", Vector2.ONE) as Vector2).is_equal_approx(game_offset),
		"a frame without shake must leave the playfield origin at the game offset"
	)

	# 결손 키 폴백: surface 에 셰이크가 없으면 두 경로 모두 0 으로 떨어져야 한다.
	var bare_surface := {"render_scale": 1.0, "game_offset": game_offset}
	_expect(
		BattleSceneDrawer.resolve_playfield_draw_shake(bare_surface) == Vector2.ZERO,
		"a surface without a shake key must not offset the actors"
	)

	_verify_stage2_quake_reaches_the_screen(drawer, game_offset, render_scale)

	if _failures.is_empty():
		print("battle_shake_actor_offset_parity_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


# 실제 결함 축: 지맥진동이 도는 동안 화면상 움직이는 것이 하나도 없으면 흔들림은
# "약한" 게 아니라 **없다**. 그래서 불리언이 아니라 화면상 이동 픽셀을 잰다.
func _verify_stage2_quake_reaches_the_screen(
	drawer: Object,
	game_offset: Vector2,
	render_scale: float
) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20260910
	var duration := 80.0 / 60.0
	var max_actor_shift := 0.0
	var max_background_shift := 0.0
	var timer := duration
	while timer > 0.0:
		var offset: Vector2 = Stage2QuakeScreenShakeState.get_offset(timer, duration, rng)
		var surface := {
			"width": 760.0,
			"height": 750.0,
			"render_scale": render_scale,
			"game_offset": game_offset,
			"shake_offset": offset,
		}
		var origin: Vector2 = drawer._resolve_playfield_transform(surface).get("origin", Vector2.ZERO)
		# 화면상 실제 이동 = 변환이 민 양 + 렌더러가 좌표에 더한 양. 배경은 후자를
		# 소비하지 않으므로 전자만 받는다. 두 항을 합쳐야 "액터가 정말 움직였는가"를
		# 잰다 — 어느 한쪽만 보면 부호가 반대인 구 계약도 통과한다(순 이동 0).
		var background_shift: Vector2 = origin - game_offset
		var actor_shift: Vector2 = (
			background_shift
			+ BattleSceneDrawer.resolve_playfield_draw_shake(surface) * render_scale
		)
		max_actor_shift = maxf(max_actor_shift, actor_shift.length())
		max_background_shift = maxf(max_background_shift, background_shift.length())
		timer -= 1.0 / 60.0
	_expect(
		max_actor_shift > 10.0,
		"stage 2 jungle quake must move the actors on screen (peak %.2f px)" % max_actor_shift
	)
	_expect(
		max_background_shift == 0.0,
		"stage 2 jungle quake must leave the shake-ignoring background at rest (peak %.2f px)" % max_background_shift
	)
