extends SceneTree

# 공 생성 인트로의 필러 오버레이 호스트는 width 없는 config 로 draw_pillar_overlay 를
# 부른다. 그 서피스가 owner 폭(와이드 1334)을 따라야 라이브 HUD 와 같은 자리에 그려진다.
# 예전엔 config 가 비어 있지 않으면 760 으로 떨어져 HUD 가 두 벌 보였다(실플레이 2026-09-15).

const Drawer := preload("res://scripts/core/battle_scene_drawer.gd")
const SceneConfig := preload("res://scripts/core/battle_scene_config.gd")
const ViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")

var _failures: Array[String] = []


class FakeOwner extends RefCounted:
	var playfield_width := 760.0
	var current_stage := 1


class FakeRegistry extends RefCounted:
	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		return instances.get(key, null)

	func get_cached_instance(key: String) -> Object:
		return instances.get(key, null)


func _init() -> void:
	# 트리 밖 캔버스: view_size 는 config 로 명시해 get_viewport_rect 에 기대지 않는다.
	var canvas := Node2D.new()
	var view_size := Vector2(1920.0, 1080.0)
	var registry := FakeRegistry.new()
	registry.instances["battle_scene_config"] = SceneConfig.new()
	registry.instances["battle_view_layout"] = ViewLayout.new()
	var owner := FakeOwner.new()
	var drawer := Drawer.new()
	for width in [Policy.DEFAULT_PLAYFIELD_WIDTH, Policy.STAGE1_PLAYFIELD_WIDTH]:
		owner.playfield_width = width
		# 공 생성 인트로 호스트가 넘기는 그대로: width 없는 비어 있지 않은 config.
		var host_surface: Dictionary = drawer._build_draw_surface(canvas, registry, {
			"context_owner": owner,
			"skip_background": true,
			"view_size": view_size,
		})
		# 배틀 셸 경로에 해당하는 최소 config(owner 와 view_size 만).
		var shell_surface: Dictionary = drawer._build_draw_surface(canvas, registry, {"context_owner": owner, "view_size": view_size})
		_expect(is_equal_approx(float(host_surface.get("width", 0.0)), width), "host surface width follows owner (%s)" % width)
		_expect(is_equal_approx(float(shell_surface.get("width", 0.0)), width), "shell surface width follows owner (%s)" % width)
		var host_layout: Dictionary = host_surface.get("layout", {})
		var shell_layout: Dictionary = shell_surface.get("layout", {})
		_expect(host_layout.get("game_offset", Vector2.ZERO) == shell_layout.get("game_offset", Vector2.ONE), "host and shell game_offset identical (%s)" % width)
		_expect(host_layout.get("game_size", Vector2.ZERO) == shell_layout.get("game_size", Vector2.ONE), "host and shell game_size identical (%s)" % width)
		var expected: Dictionary = ViewLayout.new().build_game_layout(view_size, width, 750.0)
		_expect(host_layout.get("game_size", Vector2.ZERO) == expected.get("game_size", Vector2.ONE), "host layout equals policy layout (%s)" % width)
	canvas.free()
	if _failures.is_empty():
		print("ball_spawn_pillar_overlay_width_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, label: String) -> void:
	if not condition:
		_failures.append(label)
