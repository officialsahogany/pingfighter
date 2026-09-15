extends SceneTree

const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const State := preload("res://scripts/stages/stage7/stage7_akamu_state.gd")
const Geometry := preload("res://scripts/stages/stage7/stage7_akamu_geometry_state.gd")
const Fixture := preload("res://tests/support/stage1_playfield_width_fixture.gd")
const Context := preload("res://scripts/core/battle_update_context.gd")
const Veil := preload("res://scripts/stages/stage7/stage7_akamu_cloud_veil_fx_host.gd")
const Afterimage := preload("res://scripts/stages/stage7/stage7_akamu_afterimage_fx_host.gd")
const Boss := preload("res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd")
const Hud := preload("res://scripts/stages/stage7/stage7_akamu_boss_skill_hud_renderer.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
var failures: Array[String] = []

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var canvas := Node2D.new()
	root.add_child(canvas)
	for width in [760.0, 1334.0]:
		var owner := Fixture.SelectionOwner.new()
		owner.set("current_stage", 7)
		owner.set("playfield_width", width)
		owner.set("ball_active", true)
		owner.set("boss_pos", Vector2(width * 0.8 - 50, Policy.get_boss_lane_y(width)))
		var context: Dictionary = Context.new().build_effects_context(owner, null)
		context["waiting_for_serve"] = false
		context["player_pos"] = Vector2(width * 0.5 - 77.5, Policy.get_player_lane_y(width))
		context["player_paddle_size"] = Vector2(155, 50)
		_expect(context.width == width, "production effects context width")
		_expect(Geometry.default_position(context).y == Policy.get_boss_lane_y(width), "fallback lane policy")
		var state := State.new()
		state.debug_seed_rng(20260916)
		state.update(0.0, context)
		var body := Boss.new().get_visual_rect(context)
		if width > 760.0:
			_expect(body.position.y >= Policy.get_boss_lane_y(width), "whole boss sprite clears top strip")
		else:
			_expect(body.position.y == -7.0 and body.size == Vector2(128, 128), "mobile boss visual placement unchanged")
		var hud_context := context.duplicate()
		hud_context.merge(Layout.new().build_game_layout(Vector2(1920, 1080), width, 750.0), true)
		hud_context["view_size"] = Vector2(1920, 1080)
		hud_context.merge(state.get_hud_context(null, context), true)
		var cards := Hud.new().build_card_layout(hud_context)
		_expect(cards.get("rects", []).size() == 3, "three locked-mode skill cards with or without pillars")
		state.debug_set_awakened(true)
		hud_context.merge(state.get_hud_context(null, context), true)
		_expect(Hud.new().build_card_layout(hud_context).get("rects", []).size() == 4, "awakened fourth card")
		state.debug_set_awakened(false)
		_expect(state.debug_start_clone_cast(context, true), "clone cast begins")
		for tick in range(12):
			state.update(0.1, context)
		var clone: Object = state.get("_clone_state")
		_expect(clone.entities.size() == 2, "normal clone count")
		_expect(is_equal_approx(absf(clone.entities[0].offset_x), 90.0 * width / 760.0), "clone spawn offset fraction")
		clone.entities[0].center = Vector2(width - 90, 100)
		clone.entities[0].velocity_x = 10.0
		state.update(1.0 / 60.0, context)
		_expect(is_equal_approx(clone.entities[0].center.x, width - 80), "clone travels in right extension")
		clone.entities[0].center = Vector2(width - 66, 100)
		clone.entities[0].velocity_x = 10.0
		state.update(1.0 / 60.0, context)
		_expect(is_equal_approx(clone.entities[0].center.x, width - 65), "clone right wall keeps radius and margin")
		_expect(clone.entities[0].velocity_x < 0, "clone wall reflects")
		state.reset_round()
		state.debug_spawn_shuriken(Vector2(width - 100, 320), Vector2(width - 100, 700))
		state.update(1.0 / 60.0, context)
		_expect(state.get("_shuriken_state").projectiles.size() == 1, "right extension shuriken survives")
		state.debug_spawn_shuriken(Vector2(width + 100, 320), Vector2(width + 100, 700))
		state.update(1.0 / 60.0, context)
		_expect(state.get("_shuriken_state").projectiles.size() == 1, "offscreen shuriken retires")
		state.reset_round()
		_expect(state.debug_start_cloud(context, {}, true), "cloud starts")
		var cloud: Dictionary = state.debug_get_cloud_snapshot()
		_expect(is_equal_approx(cloud.target_boss_pos.x + 50, width * 0.5), "cloud center follows width")
		_expect(cloud.home_boss_pos.y == Policy.get_boss_lane_y(width), "cloud returns to policy lane")
		state.reset_round()
		context["play_left"] = 25.0
		context["play_right"] = width - 25.0
		_expect(state.debug_start_escape(context, {}, 0.8), "escape starts")
		var escape: Dictionary = state.debug_get_escape_snapshot()
		_expect(escape.target_boss_pos.x >= 25.0 and escape.target_boss_pos.x + 100 <= width - 25.0, "escape respects live bounds")
		state.reset_for_result()
		_expect(state.get("_clone_state").entities.is_empty() and state.get("_shuriken_state").projectiles.is_empty(), "result cleanup")
		for Host in [Veil, Afterimage]:
			var host: Node2D = Host.new()
			host.attach_to_canvas(canvas)
			host.prewarm_runtime_nodes()
			var payload := {"width": width, "height": 750.0, "game_offset": Vector2(30, 40),
				"render_scale": 1.5, "alpha": 1.0, "ellipse_center": Vector2(width - 20, 350),
				"ellipse_size": Vector2(506, 644), "elapsed_sec": 1.5}
			host.sync_state(payload, true)
			var clip: Control = host.get("_playfield_clip")
			_expect(clip.clip_contents and clip.size == Vector2(width, 750), "FX clip uses logical policy width")
			_expect(host.position == Vector2(30, 40) and host.scale == Vector2(1.5, 1.5), "FX transform applies framebuffer scaling once")
			host.sync_state({"width": 760.0, "height": 750.0, "alpha": 1.0, "ellipse_size": Vector2(506, 644)}, true)
			_expect(clip.size == Vector2(760, 750), "FX reused host narrows to mobile")
			host.tear_down()
			_expect(not host.visible, "FX cleanup hides host")
			host.queue_free()
	canvas.queue_free()
	await process_frame
	if failures.is_empty():
		print("stage7_wide_geometry_smoke: ok")
	else:
		for failure in failures:
			push_error(failure)
	quit(0 if failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
