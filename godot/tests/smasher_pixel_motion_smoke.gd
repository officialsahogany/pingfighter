extends SceneTree

const Paths := preload("res://scripts/resources/battle_smasher_sprite_paths.gd")
const PixelTextures := preload("res://scripts/resources/smasher_pixel_textures.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const TextureStore := preload("res://scripts/resources/battle_texture_spec_store.gd")
const DrawContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const UpdateContext := preload("res://scripts/core/battle_update_effects_sprite_context_builder.gd")
const SpriteRenderer := preload("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")
const WallSlide := preload("res://scripts/characters/player_sprite_wall_slide.gd")
const Sockets := preload("res://scripts/characters/player_sprite_socket_catalog.gd")
const EffectsController := preload("res://scripts/effects/battle_effects_update_controller.gd")

class AnimationProbe:
	extends RefCounted
	var received: Dictionary = {}
	func update(_delta: float, context: Dictionary) -> void:
		received = context

const IDLE_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_idle_autosprite_v1_4x2_160_clean.png"
const LEFT_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_walk_left_lean_p2p_v2_4x2_160.png"
const RIGHT_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_walk_right_lean_p2p_v2_4x2_160.png"
var _failures: Array[String] = []


func _init() -> void:
	# Painted realign (2026-09-19): idle / walk are painted rear-cloud sheets and must
	# NOT pass through the nearest-sampling pixel gate. File name kept for CI lockstep.
	if Paths.SMASHER_IDLE_SHEET_PATH != IDLE_PATH \
		or Paths.PLAYER_IDLE_SPRITE_PATH != IDLE_PATH \
		or Paths.PLAYER_WALK_LEFT_SPRITE_PATH != LEFT_PATH \
		or Paths.PLAYER_WALK_RIGHT_SPRITE_PATH != RIGHT_PATH \
		or PixelTextures.is_pixel_path(IDLE_PATH) or PixelTextures.is_pixel_path(LEFT_PATH) or PixelTextures.is_pixel_path(RIGHT_PATH):
		push_error("smasher_pixel_motion_smoke: production idle/walk routes are not the painted rear-cloud sheets")
		quit(1)
		return
	var resources := BattleResources.new()
	resources.prewarm_player_textures({"selected_character_type": "smasher", "include_all_characters": false, "include_result_sheets": false})
	var textures: Dictionary = resources.get_resource_cache()
	var routes := {
		"player_idle_back_sheet": IDLE_PATH,
		"player_idle_sprite_texture": IDLE_PATH,
		"player_walk_left_texture": LEFT_PATH,
		"player_walk_right_texture": RIGHT_PATH,
	}
	var store := TextureStore.new()
	for key: String in routes:
		var texture: Texture2D = textures.get(key, null)
		_expect(texture != null and not (texture is CanvasTexture), "%s painted sheet must keep linear sampling (no pixel wrapper)" % key)
		if texture == null:
			continue
		_expect(PixelTextures.source_path(texture) == routes[key], "exact production source: %s" % key)
		_expect(texture.get_size() == Vector2(640, 320), "explicit 4x2 grid, 160px cells")
		var spec: Dictionary = store.texture_spec([key], routes[key])
		_expect(store.try_store_cached_texture_spec(spec), "threaded/cache harvest should find source")
		_expect(store.is_texture_spec_loaded(spec), "wrapped texture must satisfy prewarm loaded check")
		_expect(store.get_resource_cache()[key] == texture, "sync and prewarm reuse one texture")
		_expect(WallSlide.has_known_inset(WallSlide.get_sheet_inset_ratios(texture)), "wrapper retains wall-inset lookup")
		_expect(WallSlide.has_known_inset(WallSlide.get_sheet_vertical_inset_ratios(texture)), "wrapper retains vertical lookup")
	var timing: Dictionary = UpdateContext.new().build_context(textures, "smasher")
	_expect(not bool(timing.player_pixel_idle), "painted idle must not raise the pixel idle flag")
	_expect(is_equal_approx(float(timing.player_idle_animation_speed), 0.15), "painted idle keeps the 0.15s cadence")
	_expect(is_equal_approx(float(timing.player_sprite_animation_speed), 0.05), "painted lean-glide walk runs the 0.05s directional cadence (18px per frame at top speed)")
	_expect(is_equal_approx(float(timing.player_walk_distance_per_frame), 18.0), "walk distance budget follows the 0.05s cadence")
	var animation_probe := AnimationProbe.new()
	var effects_controller := EffectsController.new()
	effects_controller._update_actor_animation(0.016, timing, {"animation_state": animation_probe}, {})
	_expect(is_equal_approx(float(animation_probe.received.player_idle_animation_speed), 0.15), "production controller forwards the painted idle cadence to animation state")
	effects_controller._update_actor_animation(0.016, {"player_idle_animation_speed": 0.13}, {"animation_state": animation_probe}, {})
	_expect(is_equal_approx(float(animation_probe.received.player_idle_animation_speed), 0.15), "other sheets preserve historic controller fallback")
	var legacy: Dictionary = UpdateContext.new().build_context({"player_walk_right_texture": textures.get("player_dash_right_texture")}, "smasher")
	_expect(is_equal_approx(float(legacy.player_sprite_animation_speed), 0.05), "legacy/override cadence preserved")
	var dash: Texture2D = textures.get("player_dash_right_texture", null)
	_expect(dash != null and not (dash is CanvasTexture), "unrelated sheets keep their existing filtering")
	_expect(Sockets.SMASHER_SOCKETS.walk.has("left") and Sockets.SMASHER_SOCKETS.walk.has("right"), "native per-direction socket data")
	var actor: Dictionary = DrawContext.new().build({"selected_character_type": "smasher", "textures": textures}, {})
	var renderer := SpriteRenderer.new()
	for direction: int in [0, -1, 1, 0]:
		var key: String = "player_idle_back_sheet" if direction == 0 else ("player_walk_left_texture" if direction < 0 else "player_walk_right_texture")
		actor["player_walk_direction"] = direction
		for frame: int in range(8):
			actor["player_idle_frame"] = frame
			actor["player_sprite_frame"] = frame
			var drawn: Dictionary = renderer.resolve_current_sprite(actor, Rect2(0, 0, 160, 160), direction != 0, Vector2(300, 700), Vector2(155, 50), Vector2.ZERO)
			_expect(drawn.get("texture") == textures.get(key), "idle/left/right/idle route %s frame %d" % [key, frame])
			_expect(not bool(drawn.get("flip_h", false)), "native direction must not flip props")
			var expected_region := Rect2((frame % 4) * 160, (frame / 4) * 160, 160, 160)
			_expect(drawn.get("region") == expected_region, "exact cell %d" % frame)
	actor["dash_active"] = true
	actor["player_walk_direction"] = 1
	var dash_drawn: Dictionary = renderer.resolve_current_sprite(actor, Rect2(0, 0, 160, 160), true, Vector2(300, 700), Vector2(155, 50), Vector2.ZERO)
	_expect(dash_drawn.get("texture") == dash, "dash retains priority over painted walk")
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("smasher_pixel_motion_smoke: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
