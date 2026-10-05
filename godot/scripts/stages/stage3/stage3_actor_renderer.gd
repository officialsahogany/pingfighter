extends RefCounted
const Geometry := preload("res://scripts/stages/stage3/stage3_playfield_geometry.gd")
const WideFloor := preload("res://scripts/stages/common/wide_floor_extension.gd")

const Stage1PlayerActorRenderer := preload("res://scripts/stages/stage1/stage1_player_actor_renderer.gd")
const Stage1CommandoFirearmRenderer := preload("res://scripts/stages/stage1/stage1_commando_firearm_renderer.gd")
const Stage3PlayfieldRenderer := preload("res://scripts/stages/stage3/stage3_playfield_renderer.gd")
const Stage3MenheraBossActorRenderer := preload("res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd")
const Stage3MenheraSkillEffectRenderer := preload("res://scripts/stages/stage3/stage3_menhera_skill_effect_renderer.gd")
const Stage3VariantBossRenderer := preload("res://scripts/stages/stage3/stage3_variant_boss_renderer.gd")
const Stage3AliceMirrorPresentation := preload(
	"res://scripts/stages/stage3/stage3_alice_mirror_presentation.gd"
)

var playfield_renderer: Object = Stage3PlayfieldRenderer.new()
var player_renderer: Object = Stage1PlayerActorRenderer.new()
var boss_renderer: Object = Stage3MenheraBossActorRenderer.new()
var skill_effect_renderer: Object = Stage3MenheraSkillEffectRenderer.new()
var variant_boss_renderer: Object = Stage3VariantBossRenderer.new()
var alice_mirror_presentation: Object = Stage3AliceMirrorPresentation.new()
var commando_firearm_renderer: Object = Stage1CommandoFirearmRenderer.new()
var _prewarm_assets_done: bool = false
var _prewarm_step_index: int = 0
var _prewarm_detail := "begin"
var _method_argument_count_cache: Dictionary = {}


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


func prewarm_assets_step() -> bool:
	if _prewarm_assets_done:
		return true
	var names := ["playfield_renderer", "player_renderer", "boss_renderer", "variant_boss_renderer", "alice_mirror_presentation", "skill_effect_renderer", "commando_firearm_renderer"]
	_prewarm_detail = str(names[_prewarm_step_index]) if _prewarm_step_index < names.size() else "done"
	match _prewarm_step_index:
		0:
			if not _prewarm_renderer_step(playfield_renderer):
				return false
		1:
			if not _prewarm_renderer_step(player_renderer):
				return false
		2:
			if not _prewarm_renderer_step(boss_renderer):
				return false
		3:
			if not _prewarm_renderer_step(variant_boss_renderer):
				return false
		4:
			if not _prewarm_renderer_step(alice_mirror_presentation):
				return false
		5:
			if not _prewarm_renderer_step(skill_effect_renderer):
				return false
		6:
			if not _prewarm_renderer_step(commando_firearm_renderer):
				return false
		_:
			_prewarm_assets_done = true
			_prewarm_step_index = 0
			return true
	_prewarm_step_index += 1
	if _prewarm_step_index > 6:
		_prewarm_assets_done = true
		_prewarm_step_index = 0
		return true
	return false


func reset() -> void:
	if playfield_renderer != null and playfield_renderer.has_method("reset"):
		playfield_renderer.reset()
	if boss_renderer != null and boss_renderer.has_method("reset"):
		boss_renderer.reset()
	if variant_boss_renderer != null and variant_boss_renderer.has_method("reset"):
		variant_boss_renderer.reset()
	if alice_mirror_presentation != null and alice_mirror_presentation.has_method("reset"):
		alice_mirror_presentation.reset()


func get_prewarm_debug_label() -> String:
	return _prewarm_detail


func draw(canvas: CanvasItem, context: Dictionary, perf_logger: Object = null) -> void:
	if canvas == null:
		return
	var shake_offset: Vector2 = _as_vector2(context.get("shake_offset", Vector2.ZERO), Vector2.ZERO)
	var sample_start: int = _perf_begin(perf_logger)
	if _get_method_argument_count(playfield_renderer, "draw") >= 4:
		playfield_renderer.draw(canvas, context, shake_offset, perf_logger)
	else:
		playfield_renderer.draw(canvas, context, shake_offset)
	_perf_end(perf_logger, "actors.stage3.playfield", sample_start)
	sample_start = _perf_begin(perf_logger)
	alice_mirror_presentation.draw_background(canvas, context)
	_perf_end(perf_logger, "actors.stage3.alice_mirror_background", sample_start)
	sample_start = _perf_begin(perf_logger)
	skill_effect_renderer.draw(canvas, context, shake_offset)
	_perf_end(perf_logger, "actors.stage3.skill_effect", sample_start)
	sample_start = _perf_begin(perf_logger)
	player_renderer.draw(canvas, context, shake_offset)
	_perf_end(perf_logger, "actors.stage3.player", sample_start)
	sample_start = _perf_begin(perf_logger)
	if not bool(context.get("boss_soul_ascension_hidden", false)):
		if str(context.get("stage_boss_variant", "yeonmyo")) in ["teddy_bear", "alice"]:
			alice_mirror_presentation.draw_boss_glow(canvas, context, shake_offset, false)
			variant_boss_renderer.draw(canvas, context, shake_offset)
			alice_mirror_presentation.draw_boss_glow(canvas, context, shake_offset, true)
		else:
			boss_renderer.draw(canvas, context, shake_offset)
	_perf_end(perf_logger, "actors.stage3.boss", sample_start)
	sample_start = _perf_begin(perf_logger)
	commando_firearm_renderer.draw(canvas, context, shake_offset)
	_perf_end(perf_logger, "actors.stage3.commando_firearm", sample_start)
	sample_start = _perf_begin(perf_logger)
	_draw_kuromi_awakening_overlay(canvas, context)
	_perf_end(perf_logger, "actors.stage3.awakening_overlay", sample_start)


func draw_stage_foreground_overlay(
	canvas: CanvasItem,
	context: Dictionary,
	perf_logger: Object = null
) -> bool:
	var sample_start := _perf_begin(perf_logger)
	var drew := bool(alice_mirror_presentation.draw_overlay(canvas, context))
	_perf_end(perf_logger, "actors.stage3.alice_mirror_overlay", sample_start)
	return drew


func draw_stage_post_playfield(
	canvas: CanvasItem,
	context: Dictionary,
	surface: Dictionary,
	perf_logger: Object = null
) -> bool:
	if not _is_alice_mirror_context(context):
		return false
	var render_scale := maxf(0.001, float(surface.get("render_scale", 1.0)))
	var game_offset := _as_vector2(surface.get("game_offset", Vector2.ZERO), Vector2.ZERO)
	var shake_offset := _as_vector2(surface.get("shake_offset", Vector2.ZERO), Vector2.ZERO)
	var sample_start := _perf_begin(perf_logger)
	canvas.draw_set_transform(
		game_offset + shake_offset * render_scale,
		0.0,
		Vector2(render_scale, render_scale)
	)
	var drew := bool(alice_mirror_presentation.draw_post_playfield(canvas, context))
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	_perf_end(perf_logger, "actors.stage3.alice_mirror_post_playfield", sample_start)
	return drew


func clear_transient_canvas_items() -> void:
	_clear_renderer_transients(alice_mirror_presentation)
	_clear_renderer_transients(player_renderer)
	_clear_renderer_transients(boss_renderer)
	_clear_renderer_transients(variant_boss_renderer)
	_clear_renderer_transients(skill_effect_renderer)
	_clear_renderer_transients(commando_firearm_renderer)


func _draw_kuromi_awakening_overlay(canvas: CanvasItem, context: Dictionary) -> void:
	if not bool(context.get("stage3_kuromi_awakening", false)):
		return
	var width: float = maxf(1.0, float(context.get("width", Geometry.WidthPolicy.DEFAULT_PLAYFIELD_WIDTH)))
	var height: float = maxf(1.0, float(context.get("height", 750.0)))
	# 전면 어둡기는 풀블리드 세로 레터박스 띠까지(grade_rect; 760 은 전장 사각형 그대로).
	canvas.draw_rect(WideFloor.grade_rect(context, width, height), Color(0.0, 0.0, 0.0, 100.0 / 255.0))


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback


func _is_alice_mirror_context(context: Dictionary) -> bool:
	return (
		str(context.get("stage_boss_variant", "")) == "alice"
		and bool(context.get("stage3_alice_mirror_active", false))
	)


func _perf_begin(perf_logger: Object) -> int:
	if perf_logger != null and perf_logger.has_method("begin_sample"):
		return int(perf_logger.begin_sample())
	return 0


func _perf_end(perf_logger: Object, label: String, start_usec: int) -> void:
	if perf_logger != null and perf_logger.has_method("finish_sample"):
		perf_logger.finish_sample(label, start_usec)


func _clear_renderer_transients(renderer: Object) -> void:
	if renderer != null and renderer.has_method("clear_transient_canvas_items"):
		renderer.clear_transient_canvas_items()


func _prewarm_renderer_step(renderer: Object) -> bool:
	if renderer == null:
		return true
	if renderer.has_method("prewarm_assets_step"):
		var done := bool(renderer.prewarm_assets_step())
		if renderer.has_method("get_prewarm_debug_label"):
			_prewarm_detail += "." + str(renderer.get_prewarm_debug_label())
		return done
	if renderer.has_method("prewarm_assets"):
		renderer.prewarm_assets()
		return true
	if renderer.has_method("prewarm_runtime_assets_step"):
		var done := bool(renderer.prewarm_runtime_assets_step())
		if renderer.has_method("get_prewarm_debug_label"):
			_prewarm_detail += "." + str(renderer.get_prewarm_debug_label())
		return done
	if renderer.has_method("prewarm_runtime_assets"):
		renderer.prewarm_runtime_assets()
	return true


func _get_method_argument_count(target: Object, method_name: String) -> int:
	if target == null:
		return 0
	var cache_key := "%d:%s" % [target.get_instance_id(), method_name]
	if _method_argument_count_cache.has(cache_key):
		return int(_method_argument_count_cache[cache_key])
	for method_info in target.get_method_list():
		if not (method_info is Dictionary):
			continue
		if str(method_info.get("name", "")) != method_name:
			continue
		var args_value: Variant = method_info.get("args", [])
		if args_value is Array:
			var args_count: int = args_value.size()
			_method_argument_count_cache[cache_key] = args_count
			return args_count
	_method_argument_count_cache[cache_key] = 0
	return 0


# Snapshot A consumes the exact same stage/variant renderer as live draw.
func get_boss_soul_renderer(context: Dictionary) -> Object:
	if str(context.get("stage_boss_variant", "yeonmyo")) in ["teddy_bear", "alice"]:
		return variant_boss_renderer
	return boss_renderer
