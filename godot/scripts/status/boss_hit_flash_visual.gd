extends RefCounted

## Shared "the boss just took a hit" BODY reaction.
##
## Referenced via `const HitFlashVisual := preload(...)` by the boss actor
## renderers (no global class_name, so headless test runs do not depend on the
## editor regenerating the global script class cache).
##
## Before this module the only hit feedback was at the CONTACT POINT
## (`impact_effects_renderer.gd` flashes/rings/sparks at the ball position).
## The boss sprite itself never reacted, so a hit read as "something sparked
## near a calm boss" instead of "the boss got hit" — the same illness the
## header of boss_electric_stun_visual.gd already recorded for electrocution.
##
## `modulate` is a MULTIPLY tint, so it can only darken; it can never produce a
## white over-exposure flash. That is why this needs a real fragment shader
## (`res://shaders/boss_hit_flash.gdshader`) rather than another modulate pass.
##
## Renderer contract (2 lines around the body sprite draw, nothing else):
##
##     var flash_token: Variant = HitFlashVisual.begin_body_flash(canvas, context)
##     ... existing body sheet draw ...
##     HitFlashVisual.end_body_flash(canvas, flash_token)
##
## `begin_body_flash` returns `false` when no flash is active and then writes
## nothing at all, so the wrap is free on every non-hit frame. Wrap ONLY the
## body sprite draw: anything drawn between begin/end also gets the flash.
##
## State producer: `boss_actor_animation_state.gd` owns the frame-stepped
## envelope (triggered from `paddle_bounce_boss_post_hit_handler.gd` through
## `paddle_bounce_event_router.trigger_boss_hit_flash`) and publishes
## `boss_hit_flash_active` / `boss_hit_flash_strength` / `boss_hit_flash_tier`
## into the draw context. Because the envelope lives in the animation state, the
## existing `animation_state.reset()` in `ball_round_actor_cleanup.gd` already
## clears it on score / serve wait / round restart / reset / cancel.

const ElectricStunVisual := preload("res://scripts/status/boss_electric_stun_visual.gd")
const BossHitFlashShader := preload("res://shaders/boss_hit_flash.gdshader")

const TIER_NORMAL := 0
const TIER_DRIVE := 1
const TIER_POWER := 2

## Per-tier flash colour temperature. Harder hit -> whiter/hotter.
const TINT_NORMAL := Color(1.0, 0.90, 0.78, 1.0)
const TINT_DRIVE := Color(1.0, 0.95, 0.86, 1.0)
const TINT_POWER := Color(1.0, 1.0, 1.0, 1.0)

## Electric-stun composition. The stun's own cyan `body_modulate` still arrives
## as the vertex colour and is multiplied into the base inside the shader, so
## neither effect erases the other; the flash tint leans cyan-white and its gain
## is pulled down so the combined peak stays strictly BELOW the solo-flash peak
## instead of doubling up.
const STUN_TINT := Color(0.80, 0.92, 1.0, 1.0)
const STUN_GAIN := 0.82

const OVEREXPOSE_GAIN := 0.30

static var _material: ShaderMaterial = null


## Boot/loading-time material creation. Never build the ShaderMaterial on the
## first visible battle frame; `battle_pso_prewarmer.gd` also renders one quad
## through it so the PSO is compiled before a hit can land.
static func prewarm() -> void:
	_get_material()


static func get_shader_material() -> ShaderMaterial:
	return _get_material()


static func strength(context: Dictionary) -> float:
	if not bool(context.get("boss_hit_flash_active", false)):
		return 0.0
	return clampf(float(context.get("boss_hit_flash_strength", 0.0)), 0.0, 1.0)


static func is_active(context: Dictionary) -> bool:
	return strength(context) > 0.001


static func tier_tint(tier: int) -> Color:
	match tier:
		TIER_POWER:
			return TINT_POWER
		TIER_DRIVE:
			return TINT_DRIVE
		_:
			return TINT_NORMAL


## Installs the flash material on `canvas` for the following draw commands.
## Returns `false` (a bool sentinel, NOT a Material) when nothing was installed,
## so `end_body_flash` can tell "no flash" apart from "the canvas legitimately
## had a null material". Allocation-free: the material is a static singleton and
## the sentinel is a bool, so this is safe inside `_draw`.
static func begin_body_flash(canvas: CanvasItem, context: Dictionary) -> Variant:
	if canvas == null:
		return false
	var flash_strength: float = strength(context)
	if flash_strength <= 0.001:
		return false
	var material: ShaderMaterial = _get_material()
	if material == null:
		return false
	var tier: int = int(context.get("boss_hit_flash_tier", TIER_NORMAL))
	var stun_blend: float = 1.0 if ElectricStunVisual.is_active(context) else 0.0
	material.set_shader_parameter("flash_strength", flash_strength)
	material.set_shader_parameter("flash_tint", tier_tint(tier))
	material.set_shader_parameter("stun_blend", stun_blend)
	material.set_shader_parameter("stun_flash_tint", STUN_TINT)
	material.set_shader_parameter("stun_gain", STUN_GAIN)
	material.set_shader_parameter("overexpose_gain", OVEREXPOSE_GAIN)
	var previous: Material = canvas.material
	canvas.material = material
	return previous


static func end_body_flash(canvas: CanvasItem, token: Variant) -> void:
	if canvas == null or typeof(token) == TYPE_BOOL:
		return
	canvas.material = token as Material


## Peak effective strength actually fed to the shader for a tier, including the
## electric-stun composition gain. Used by the smoke to pin the composition rule.
static func effective_strength(flash_strength: float, electric_stun_active: bool) -> float:
	var gain: float = STUN_GAIN if electric_stun_active else 1.0
	return clampf(flash_strength * gain, 0.0, 1.0)


static func _get_material() -> ShaderMaterial:
	if _material != null:
		return _material
	var material := ShaderMaterial.new()
	material.shader = BossHitFlashShader
	material.set_shader_parameter("flash_strength", 0.0)
	material.set_shader_parameter("flash_tint", TINT_NORMAL)
	material.set_shader_parameter("stun_blend", 0.0)
	material.set_shader_parameter("stun_flash_tint", STUN_TINT)
	material.set_shader_parameter("stun_gain", STUN_GAIN)
	material.set_shader_parameter("overexpose_gain", OVEREXPOSE_GAIN)
	_material = material
	return _material
