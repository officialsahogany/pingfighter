extends SceneTree

# SB-1 (2026-09-16): 산적 화약탄 FX 호스트 균일 render_scale + 클립 폭 width, 폭발 표시 원 = 판정 원.
# 계약 1: 호스트 변환은 균일 — position = game_offset, scale = ONE * render_scale, clip.size = (width, 750),
#         스크린 클립 사각 = (0,0)~(width,750) 을 픽셀로 옮긴 것. 폭 변경(760↔1334) 시 sync 가 갱신.
# 계약 2: 투사체·신관 링·폭발 존은 760/1334 두 폭에서 같은 화면 종횡비(1:1) — scale.x == scale.y, 클립 폭 == width.
# 계약 3: 폭발 판정 원(반지름 133, 중심 = 착탄점) == 표시 원(explosion_zones[].radius). 경계 안 132 스턴+넉백,
#         밖 134 없음, 좌우·상하 4방향 대칭.
# 반증(RED 기대): SANJEOK_BOMB_SCALE_REVERSE=nonuniform (옛 game_size/(760,750) 비균일 scale 복귀),
#                 SANJEOK_BOMB_SCALE_REVERSE=clip760 (클립 760 고정).

const Bomb := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_state.gd")
const FxHost := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_fx_host.gd")
const Renderer := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_renderer.gd")
const GrenadeRenderer := preload("res://scripts/items/active_item_throw_grenade_renderer.gd")
const Explosion := preload("res://scripts/effects/grenade_explosion_drawer.gd")
const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const ScreenClip := preload("res://scripts/effects/screen_clip_canvas_material.gd")
const Layout := preload("res://scripts/core/battle_view_layout.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const Status := preload("res://scripts/status/status_effect_state.gd")
const Movement := preload("res://scripts/characters/player_movement_state.gd")

const LEGACY_FIELD := Vector2(760.0, 750.0)
const WIDE := 1334.0

var failures: Array[String] = []
var assertions := 0
var _reverse := ""


func _init() -> void:
	_reverse = OS.get_environment("SANJEOK_BOMB_SCALE_REVERSE")
	call_deferred("_run")


func _run() -> void:
	_hydrate_fixture_if_unreadable(GrenadeRenderer.POKHWATAN_PROJECTILE_PATH)
	_hydrate_fixture_if_unreadable(Explosion.POKHWATAN_IMPACT_STAMP_PATH)
	var canvas := Node2D.new()
	canvas.name = "Canvas"
	root.add_child(canvas)
	var renderer := Renderer.new()
	renderer.prewarm_assets()
	renderer.prewarm_runtime_nodes(canvas)
	var host: Node2D = renderer.host
	_expect(host != null and host.is_inside_tree(), "production renderer attaches the prewarmed host")
	if host == null:
		_finish()
		return
	_expect(host.clip.size == LEGACY_FIELD and host.clip.clip_contents, "boot default clip stays (760, 750) before any sync")
	var bombs := [{"start_position": Vector2(700.0, 55.0), "target_position": Vector2(667.0, 375.0), "position": Vector2(690.0, 120.0), "rotation_degrees": 90.0, "trail": []}]
	var explosions := [{"position": Vector2(667.0, 375.0), "radius": Bomb.EXPLOSION_RADIUS, "duration_frames": 23.0, "max_duration_frames": 25.0, "active": true, "explosion_style": Explosion.POKHWATAN_EXPLOSION_STYLE}]

	# 계약 1/2 — 760 레거시(뷰 950x900 → 30px 세로 여백 레이아웃) 와 1334 풀블리드(1334x750, 2020x1246).
	var cases := [
		{"label": "760 legacy 950x900", "view": Vector2(950.0, 900.0), "width": 760.0},
		{"label": "1334 full bleed 1334x750", "view": Vector2(1334.0, 750.0), "width": WIDE},
		{"label": "1334 full bleed 2020x1246", "view": Vector2(2020.0, 1246.0), "width": WIDE},
		{"label": "760 legacy again (width toggle back)", "view": Vector2(950.0, 900.0), "width": 760.0},
		{"label": "1334 full bleed again (width toggle forward)", "view": Vector2(2020.0, 1246.0), "width": WIDE},
	]
	for case: Dictionary in cases:
		var label := str(case["label"])
		var width := float(case["width"])
		var layout: Dictionary = Layout.new().build_game_layout(case["view"], width, 750.0)
		var context := _draw_context(layout, width, bombs, explosions)
		renderer.draw(canvas, context, Vector2.ZERO)
		_apply_reverse(host, context)
		var render_scale := float(layout["render_scale"])
		var game_offset: Vector2 = layout["game_offset"]
		_expect(host.visible and host.layer.bombs.size() == 1 and host.layer.explosions.size() == 1, "host shows bomb + explosion: " + label)
		_expect(host.position.is_equal_approx(game_offset), "position == game_offset: " + label)
		_expect(host.scale.is_equal_approx(Vector2.ONE * render_scale), "scale == ONE * render_scale (%s): %s" % [str(host.scale), label])
		_expect(is_equal_approx(host.scale.x, host.scale.y), "uniform scale.x == scale.y: " + label)
		_expect(host.clip.size.is_equal_approx(Vector2(width, 750.0)), "clip.size == (width, 750) (%s): %s" % [str(host.clip.size), label])
		var debug: Dictionary = host.get_debug_state()
		var to_pixels: Transform2D = host.get_viewport().get_final_transform() * host.get_global_transform_with_canvas()
		var clip_min: Vector2 = debug["screen_clip_min_px"]
		var clip_max: Vector2 = debug["screen_clip_max_px"]
		_expect(clip_min.is_equal_approx(to_pixels * Vector2.ZERO) and clip_max.is_equal_approx(to_pixels * Vector2(width, 750.0)), "screen clip rect == (0,0)~(width,750) in framebuffer px (%s ~ %s): %s" % [str(clip_min), str(clip_max), label])
		# 프레임버퍼 px 는 창 stretch 를 더 곱하므로 그 배율을 나눈 뒤 폭/높이 비가 width/750 인지 본다(옛 코드는 760/750 고정).
		var final_scale: Vector2 = host.get_viewport().get_final_transform().get_scale()
		var span := clip_max - clip_min
		_expect(is_equal_approx((span.x / final_scale.x) / (span.y / final_scale.y), width / 750.0) and is_equal_approx(span.y / final_scale.y, 750.0 * render_scale), "screen clip rect aspect == width/750 and height == 750*s (span %s): %s" % [str(span), label])
		# 계약 2 — 같은 호스트 변환으로 42px 정사각 투사체와 반지름 133 원이 화면에서도 1:1 이다.
		var xform: Transform2D = host.get_global_transform()
		var projectile_w := (xform * Vector2(GrenadeRenderer.GRENADE_DRAW_SIZE, 0.0) - xform * Vector2.ZERO).length()
		var projectile_h := (xform * Vector2(0.0, GrenadeRenderer.GRENADE_DRAW_SIZE) - xform * Vector2.ZERO).length()
		_expect(absf(projectile_w / projectile_h - 1.0) < 0.001, "42px projectile keeps 1:1 on screen (w/h=%.3f): %s" % [projectile_w / projectile_h, label])
		var radius_x := (xform * Vector2(Bomb.EXPLOSION_RADIUS, 0.0) - xform * Vector2.ZERO).length()
		var radius_y := (xform * Vector2(0.0, Bomb.EXPLOSION_RADIUS) - xform * Vector2.ZERO).length()
		_expect(absf(radius_x / radius_y - 1.0) < 0.001 and is_equal_approx(radius_x, Bomb.EXPLOSION_RADIUS * render_scale), "explosion radius 133 maps to 133*s on both axes (%.1f / %.1f): %s" % [radius_x, radius_y, label])
	_expect(Policy.is_full_bleed(WIDE) and not Policy.is_full_bleed(760.0), "1334 is the desktop full-bleed width, 760 is legacy")
	# 계약 1 — render_scale 이 없으면 game_size.y / 750 을 균일 배율로 쓴다(옛 game_size/(760,750) 가 아님).
	var wide_layout: Dictionary = Layout.new().build_game_layout(Vector2(2020.0, 1246.0), WIDE, 750.0)
	var no_scale_context := _draw_context(wide_layout, WIDE, bombs, explosions)
	no_scale_context.erase("render_scale")
	renderer.draw(canvas, no_scale_context, Vector2.ZERO)
	_apply_reverse(host, no_scale_context)
	_expect(host.scale.is_equal_approx(Vector2.ONE * float(wide_layout["game_size"].y) / 750.0), "missing render_scale falls back to game_size.y / 750 uniformly, got %s" % str(host.scale))
	_expect(is_equal_approx(FxHost.resolve_render_scale({"game_size": Vector2(2020.0, 1135.0)}), 1135.0 / 750.0) and is_equal_approx(FxHost.resolve_render_scale({"render_scale": 1.5, "game_size": Vector2(9.0, 9.0)}), 1.5), "resolve_render_scale prefers context render_scale, else height ratio")
	_expect(FxHost.field_size({"width": WIDE}) == Vector2(WIDE, 750.0) and FxHost.field_size({}) == LEGACY_FIELD, "field_size follows context width with 760 default")
	# 가시성 게이트와 정리 — 산적이 아니거나 그릴 것이 없으면 호스트를 내린다.
	renderer.draw(canvas, {"boss_sprite_identity": "podo", "sanjeok_bombs": bombs, "game_offset": Vector2.ZERO}, Vector2.ZERO)
	_expect(not host.visible and host.layer.bombs.is_empty(), "non-sanjeok identity tears the host down")
	renderer.draw(canvas, _draw_context(wide_layout, WIDE, bombs, explosions), Vector2.ZERO)
	renderer.clear_transient_canvas_items()
	_expect(not host.visible and host.layer.explosions.is_empty() and host.clip.size.is_equal_approx(Vector2(WIDE, 750.0)), "cleanup retires draw state and keeps the last field size for the next sync")

	_verify_judgment_circle()
	_verify_wide_update_path()
	canvas.free()
	_finish()


# 계약 3 — 판정 원은 표시 원과 같은 반지름 133, 중심 = 착탄점, 4방향 대칭.
func _verify_judgment_circle() -> void:
	var status := Status.new()
	var motion := Movement.new()
	var deps := {"status_effect_state": status, "movement_state": motion}
	var bomb := Bomb.new()
	var paddle := Vector2(100.0, 40.0)
	var center := Vector2(WIDE * 0.5, 375.0)
	var context := {"current_stage": 1, "width": WIDE, "height": 750.0, "player_paddle_size": paddle}
	for direction: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
		for distance: float in [132.0, 134.0]:
			status.reset()
			motion.reset()
			bomb.reset()
			context["player_pos"] = center + direction * distance - paddle * 0.5
			bomb._explode(center, context, deps)
			var inside := distance <= Bomb.EXPLOSION_RADIUS
			var zone: Dictionary = bomb.explosion_zones[0] if not bomb.explosion_zones.is_empty() else {}
			_expect(zone.get("position", Vector2.ZERO) == center and is_equal_approx(float(zone.get("radius", 0.0)), Bomb.EXPLOSION_RADIUS), "displayed zone = judgment circle (center, radius 133): %s %.0f" % [str(direction), distance])
			_expect(status.is_player_stun_active() == inside, "stun inside 132 / none at 134, direction %s distance %.0f" % [str(direction), distance])
			_expect((motion.knockback_timer > 0.0) == inside, "knockback uses the same circle, direction %s distance %.0f" % [str(direction), distance])
	_expect(is_equal_approx(Bomb.EXPLOSION_RADIUS, 133.0), "radius stays 190 * 0.70 = 133")


# 계약 3/4 — 1334 전장 update() 경로: 760 오른쪽 바깥(x > 760)의 플레이어에게 착탄해 1회 판정한다.
func _verify_wide_update_path() -> void:
	var status := Status.new()
	var motion := Movement.new()
	var deps := {"status_effect_state": status, "movement_state": motion}
	var bomb := Bomb.new()
	bomb.cooldown_remaining_frames = 0.0
	var paddle := Vector2(100.0, 40.0)
	var context := {"current_stage": 1, "ball_active": true, "width": WIDE, "height": 750.0, "boss_pos": Vector2(617.0, 49.0),
		"boss_paddle_width": 100.0, "player_pos": Vector2(1150.0, 688.0), "player_paddle_size": paddle}
	bomb.update(1.0, context, deps, false)
	_expect(bomb.bombs.is_empty() and bomb.is_winding_up(), "ready frame starts the wind-up (feedback28 B7)")
	bomb.update(Bomb.WINDUP_FRAMES, context, deps, false)
	_expect(bomb.bombs.size() == 1 and bomb.bombs[0]["target_position"] == Vector2(1200.0, 708.0), "1334 field target is the player center beyond x=760 (no 760 clamp)")
	bomb.update(Bomb.FUSE_FRAMES, context, deps, false)
	_expect(bomb.bombs.is_empty() and bomb.explosion_zones.size() == 1 and status.is_player_stun_active() and motion.knockback_timer > 0.0, "detonation hits the wide-field player once at landing")
	var stun_before: float = float(status.get_status("player", "stun").get("remaining_frames", 0.0))
	_expect(is_equal_approx(stun_before, Bomb.STUN_FRAMES), "stun stays 1.2s (72 frames) at detonation")
	# D1 가정(현행 유지): 존이 남아 있는 동안 원 안으로 들어와도 재판정하지 않는다.
	status.reset()
	motion.reset()
	context["player_pos"] = Vector2(1150.0, 688.0)
	bomb.update(1.0, context, deps, false)
	_expect(not bomb.explosion_zones.is_empty() and not status.is_player_stun_active() and motion.knockback_timer == 0.0, "D1 assumption: no re-hit while the zone lingers (single landing-frame judgment)")


func _draw_context(layout: Dictionary, width: float, bombs: Array, explosions: Array) -> Dictionary:
	return {"boss_sprite_identity": "sanjeok", "width": width, "height": 750.0,
		"game_offset": layout["game_offset"], "game_size": layout["game_size"], "render_scale": layout["render_scale"],
		"sanjeok_bombs": bombs, "sanjeok_bomb_explosions": explosions, "sanjeok_bomb_fuse_ratio": 0.5}


# 반증 토글: 옛 코드 상태를 sync 직후 그대로 되돌려 씰이 그것을 RED 로 잡는지 본다.
func _apply_reverse(host: Node2D, context: Dictionary) -> void:
	if _reverse == "nonuniform":
		host.scale = Vector2(context["game_size"]) / LEGACY_FIELD
	elif _reverse == "clip760":
		host.clip.size = LEGACY_FIELD
		var to_pixels: Transform2D = host.get_viewport().get_final_transform() * host.get_global_transform_with_canvas()
		ScreenClip.apply_clip(host.layer.material, true, to_pixels * Vector2.ZERO, to_pixels * LEGACY_FIELD)


# 격리 트리(LFS 포인터·미추적 아트)에서도 프리웜 경고 없이 돌도록, 읽을 수 없는 아트만 8x8 픽스처로 대체한다.
func _hydrate_fixture_if_unreadable(path: String) -> void:
	if Loader.get_cached_texture(path) != null:
		return
	if FileAccess.file_exists(path):
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		if image != null and not image.is_empty():
			return
	elif ResourceLoader.exists(path, "Texture2D"):
		return
	var fixture := Image.create(8, 8, false, Image.FORMAT_RGBA8)
	fixture.fill(Color(1.0, 0.5, 0.1, 1.0))
	Loader.store_texture(path, ImageTexture.create_from_image(fixture))


func _expect(condition: bool, label: String) -> void:
	assertions += 1
	if not condition:
		failures.append(label)


func _finish() -> void:
	if failures.is_empty():
		print("tower_sanjeok_bomb_scale_smoke: ok assertions=%d uniform_scale=1 clip_width=context widths=760,1334 views=950x900,1334x750,2020x1246 judgment_circle=4dir radius=133 reverse=%s" % [assertions, _reverse if _reverse != "" else "none"])
	else:
		for failure in failures:
			push_error(failure)
	quit(0 if failures.is_empty() else 1)
