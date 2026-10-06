extends "res://scripts/core/battle_field_fx_host.gd"

const ScreenClip := preload("res://scripts/effects/screen_clip_canvas_material.gd")
const RingCache := preload("res://scripts/effects/impact_shockwave_texture_cache.gd")
const Bomb := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_state.gd")
const Highframe := preload("res://scripts/tower_ascent/tower_sanjeok_highframe_renderer.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
# Boot default only. sync() resizes the clip to the context width (760 legacy / 1334 full bleed).
const BOOT_FIELD_SIZE := Vector2(WidthPolicy.DEFAULT_PLAYFIELD_WIDTH, WidthPolicy.PLAYFIELD_HEIGHT)
var clip: Control
var layer: BombCanvas

class BombCanvas:
	extends Node2D
	var grenade: Object
	var ring: Texture2D
	var bombs: Array = []
	var explosions: Array = []
	var fuse_ratio := 0.0
	var shake := Vector2.ZERO
	var windup: Dictionary = {}
	# The drawn fist of the current high-frame windup cell (not the state's release point).
	var hand := Vector2.ZERO
	func _draw() -> void:
		if ring != null:
			for bomb: Dictionary in bombs:
				var center: Vector2 = bomb["target_position"] + shake
				var size := Vector2.ONE * Bomb.EXPLOSION_RADIUS * 2.0 / RingCache.RING_RADIUS_RATIO
				draw_texture_rect(ring, Rect2(center - size * 0.5, size), false, Color(1.0, 0.30, 0.08, 0.35 + fuse_ratio * 0.35))
		if bool(windup.get("active", false)):
			# 피드백28 B7: 준비 중 보스 손의 폭탄(표적 링 없음)과 커지는 불씨 맥동.
			var progress := clampf(float(windup.get("progress", 0.0)), 0.0, 1.0)
			if ring != null:
				var glow := Vector2.ONE * lerpf(28.0, 60.0, progress) / RingCache.RING_RADIUS_RATIO
				draw_texture_rect(ring, Rect2(hand + shake - glow * 0.5, glow), false, Color(1.0, 0.55, 0.15, 0.20 + 0.45 * progress))
			grenade.draw_grenades(self, [{"position": hand, "rotation_degrees": sin(progress * TAU * 2.0) * 14.0, "trail": []}], shake)
		grenade.draw_grenades(self, bombs, shake)
		grenade.draw_explosion_zones(self, explosions, shake)


func prepare(grenade: Object, ring: Texture2D) -> void:
	clip = Control.new()
	clip.name = "SanjeokBombPlayfieldClip"
	clip.size = BOOT_FIELD_SIZE
	clip.clip_contents = true
	clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(clip)
	layer = BombCanvas.new()
	layer.grenade = grenade
	layer.ring = ring
	layer.material = ScreenClip.build_material()
	clip.add_child(layer)
	hide()
	set_process(false)
	set_physics_process(false)


# Uniform field-unit -> screen-px factor. `game_size` is already render_scale-multiplied
# screen px from BattleViewLayout, so `game_size / (760, 750)` becomes (1.755·s, s) on the
# 1334 full-bleed field: that non-uniform stretch squashed the bomb icon, fuse ring and
# explosion circle sideways while the hit test stayed a true circle.
static func resolve_render_scale(context: Dictionary) -> float:
	if context.has("render_scale"):
		return maxf(0.001, float(context["render_scale"]))
	var game_size: Vector2 = context.get("game_size", BOOT_FIELD_SIZE)
	return maxf(0.001, game_size.y / float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))


static func field_size(context: Dictionary) -> Vector2:
	return Vector2(float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)), float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))


func sync(context: Dictionary, shake: Vector2) -> void:
	var bombs: Array = context.get("sanjeok_bombs", [])
	var explosions: Array = context.get("sanjeok_bomb_explosions", [])
	var windup: Dictionary = context.get("sanjeok_bomb_windup", {})
	var winding_up := bool(windup.get("active", false))
	if str(context.get("boss_sprite_identity", "")) != "sanjeok" or (bombs.is_empty() and explosions.is_empty() and not winding_up):
		tear_down()
		return
	var game_offset: Vector2 = context.get("game_offset", Vector2.ZERO)
	if not position.is_equal_approx(game_offset):
		position = game_offset
	var uniform := Vector2.ONE * resolve_render_scale(context)
	if not scale.is_equal_approx(uniform):
		scale = uniform
	var size := field_size(context)
	# Control.size writes re-layout even when unchanged; gate the assignment.
	if not clip.size.is_equal_approx(size):
		clip.size = size
	var to_pixels := get_viewport().get_final_transform() * get_global_transform_with_canvas()
	ScreenClip.apply_clip(layer.material, true, to_pixels * Vector2.ZERO, to_pixels * size)
	layer.bombs = bombs
	layer.explosions = explosions
	layer.windup = windup if winding_up else {}
	if winding_up:
		layer.hand = Highframe.bomb_hand_point(context)
	layer.fuse_ratio = float(context.get("sanjeok_bomb_fuse_ratio", 0.0))
	layer.shake = shake
	process_mode = Node.PROCESS_MODE_INHERIT
	show()
	layer.queue_redraw()


func tear_down(free_self: bool = false) -> void:
	if layer != null:
		layer.bombs = []
		layer.explosions = []
		layer.windup = {}
		layer.queue_redraw()
	super.tear_down(free_self)


func get_debug_state() -> Dictionary:
	var material: ShaderMaterial = layer.material as ShaderMaterial if layer != null else null
	return {
		"visible": visible, "position": position, "scale": scale,
		"clip_size": clip.size if clip != null else Vector2.ZERO,
		"clip_contents": clip != null and clip.clip_contents,
		"screen_clip_min_px": material.get_shader_parameter("screen_clip_min_px") if material != null else Vector2.ZERO,
		"screen_clip_max_px": material.get_shader_parameter("screen_clip_max_px") if material != null else Vector2.ZERO,
	}
