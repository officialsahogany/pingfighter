extends SceneTree

const Paths := preload("res://scripts/resources/battle_smasher_sprite_paths.gd")
const PixelTextures := preload("res://scripts/resources/smasher_pixel_textures.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const DrawContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const SpriteRenderer := preload("res://scripts/stages/stage1/stage1_player_sprite_renderer.gd")
const AnimationState := preload("res://scripts/characters/actor_animation_state.gd")
const BounceController := preload("res://scripts/ball/paddle_bounce_controller.gd")
const BounceState := preload("res://scripts/ball/paddle_bounce_state.gd")
const WallSlide := preload("res://scripts/characters/player_sprite_wall_slide.gd")
const Sockets := preload("res://scripts/characters/player_sprite_socket_catalog.gd")

# Painted realign (2026-09-19): the production attack pair is the pose-to-pose
# painted shield-thrust / beopgu-chop set. The file keeps its historical name so
# CI lockstep lists stay stable; the seal now guards the painted routes.
const LEFT_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_attack_left_shield_bash_p2p_v1_4x4_160.png"
const RIGHT_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_attack_right_beopgu_smash_p2p_v1_4x4_160.png"
const IDLE_PATH := "res://assets/sprites/smasher/hanmiryang_rear_cloud_idle_autosprite_v1_4x2_160_clean.png"
var _failures: Array[String] = []


func _init() -> void:
	if Paths.SMASHER_ATTACK_LEFT_SHEET_PATH != LEFT_PATH or Paths.SMASHER_ATTACK_RIGHT_SHEET_PATH != RIGHT_PATH:
		push_error("smasher_pixel_attack_smoke: production attack routes are not the painted shield/beopgu pair")
		quit(1)
		return
	var resources := BattleResources.new()
	resources.prewarm_player_textures({"selected_character_type": "smasher", "include_all_characters": false, "include_result_sheets": false})
	var textures: Dictionary = resources.get_resource_cache()
	var actor: Dictionary = DrawContext.new().build({"selected_character_type": "smasher", "textures": textures}, {})
	var renderer := SpriteRenderer.new()
	var animation := AnimationState.new()
	var bounce := BounceController.new()
	for offset: float in [-70.0, -0.01, 0.0, 0.01, 70.0]:
		animation.reset()
		var context := {
			"selected_character_type": "smasher", "ball_pos": Vector2(377.5 + offset, 700),
			"ball_vel": Vector2(0, 8), "ball_size": 28.6, "player_pos": Vector2(300, 700),
			"player_has_hit_sprite": true, "player_hit_anim_duration": 0.72,
			"paddle_width": 155.0, "min_ball_speed": 4.0, "max_ball_speed": 40.0,
		}
		var result: Dictionary = bounce.bounce(300.0, 155.0, true, context, {"paddle_bounce_state": BounceState.new(), "animation_state": animation})
		_expect(not result.is_empty(), "real paddle bounce completed")
		var state: Dictionary = animation.get_draw_context()
		_expect(bool(state.player_hit_active), "real contact activates the animation")
		_expect(int(state.player_hit_side) == (-1 if offset < 0 else 1), "contact side is relative to paddle center, including near-center/zero cases")
		actor.merge(state, true)
		actor["player_walk_direction"] = 1 if offset < 0 else -1
		var expected_path: String = LEFT_PATH if offset < 0 else RIGHT_PATH
		for frame: int in range(16):
			actor["player_hit_frame"] = frame
			var drawn: Dictionary = renderer.resolve_current_sprite(actor, Rect2(0, 0, 160, 160), true, Vector2(300, 700), Vector2(155, 50), Vector2.ZERO)
			var texture: Texture2D = drawn.get("texture", null)
			_expect(PixelTextures.source_path(texture) == expected_path, "hit side overrides opposite movement direction")
			_expect(not (texture is CanvasTexture), "painted attack must not be wrapped in the nearest-sampling pixel gate")
			_expect(texture != null and texture.get_size() == Vector2(640, 640), "explicit 4x4/16/160 contract")
			_expect(not bool(drawn.get("flip_h", false)), "native shield/racket attack must not mirror")
			@warning_ignore("integer_division")
			var region := Rect2((frame % 4) * 160, (frame / 4) * 160, 160, 160)
			_expect(drawn.get("region") == region, "all 16 attack cells resolve in order")
			_expect(WallSlide.has_known_inset(WallSlide.get_sheet_inset_ratios(texture, false, region)), "attack cell has offline wall anchors")
			var sockets: Dictionary = Sockets.resolve_screen_sockets("smasher", "attack", "left" if offset < 0 else "right", frame, Rect2(0, 0, 160, 160))
			var head: Vector2 = sockets.get("head_top", Vector2.ZERO)
			_expect(head.x >= 55.0 and head.x <= 92.0 and head.y >= 20.0 and head.y <= 38.0, "head attachment follows the hair top through the lunge, not the raised bronze beopgu")
	actor["player_hit_active"] = false
	var recovered: Dictionary = renderer.resolve_current_sprite(actor, Rect2(0, 0, 160, 160), false, Vector2(300, 700), Vector2(155, 50), Vector2.ZERO)
	_expect(PixelTextures.source_path(recovered.get("texture")) == IDLE_PATH and Paths.SMASHER_IDLE_SHEET_PATH == IDLE_PATH, "attack release returns to the painted rear-cloud idle")
	if not _failures.is_empty():
		for failure: String in _failures:
			push_error(failure)
		quit(1)
		return
	print("smasher_pixel_attack_smoke: ok")
	quit(0)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
