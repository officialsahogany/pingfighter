extends RefCounted

const BattleRenderQuality := preload("res://scripts/core/battle_render_quality.gd")
const BallRenderInterpolation := preload("res://scripts/ball/ball_render_interpolation.gd")
const WeatherRiftRoundBridge := preload("res://scripts/core/weather_rift_round_bridge.gd")

var _method_accepts_argument_count_cache: Dictionary = {}
var _rift_bridge: Object = WeatherRiftRoundBridge.new()


func update_weather(owner: Object, registry: Object, delta: float) -> void:
	var weather: Object = _get_weather(registry)
	if weather != null and weather.has_method("update"):
		weather.update(owner, registry, delta)


# 혼란의 틈: 서브 콜백이 본 공을 내보내기 전에 묻는다. true 면 이번 서브는 틈의 발사가 맡았다.
func try_begin_rift_serve(owner: Object, registry: Object) -> bool:
	return _rift_bridge.try_begin_serve(_get_weather(registry), owner, registry)


# 혼란의 틈 공 세 개의 물리 틱. update_ball 콜백 끝(패들 이동 뒤, 본 공과 같은 자리)에서 부른다.
func update_rift_balls(owner: Object, registry: Object, delta: float) -> void:
	_rift_bridge.update(_get_weather(registry), owner, registry, delta)


# 본 공 파이프라인의 득점 이벤트가 평소 경로(handle_score_event)보다 먼저 묻는다. 본 공 자리를 넘겨받은
# 틈의 공이 나간 것이면 다리가 즉시 차감 또는 최종 득점으로 처리하고 true 를 돌려준다.
func try_route_rift_ball_score(scoring_side: String, owner: Object, registry: Object) -> bool:
	return _rift_bridge.try_route_ball_score(_get_weather(registry), scoring_side, owner, registry)


# 모든 득점 경로가 모이는 경계(battle_scene_match_event_driver.handle_score_event)에서 부른다.
func on_score_boundary(registry: Object) -> void:
	_rift_bridge.on_score_boundary(_get_weather(registry))


func get_rift_bridge() -> Object:
	return _rift_bridge


func on_round_start(owner: Object, registry: Object) -> Dictionary:
	var weather: Object = _get_weather(registry)
	if weather == null or not weather.has_method("advance_round_start"):
		return {}
	var result: Dictionary = weather.advance_round_start(owner, registry)
	_arm_baal_boots_if_needed(owner, registry, weather)
	return result


func draw_weather(canvas: CanvasItem, registry: Object, shake_offset: Vector2 = Vector2.ZERO, draw_context: Dictionary = {}) -> void:
	var weather: Object = _get_weather(registry)
	if not _should_draw_weather_instance(weather, draw_context):
		return
	var renderer: Object = _get_instance(registry, "weather_event_renderer")
	var effect_lod_scale: float = BattleRenderQuality.effect_scale(draw_context)
	_sync_rift_main_render_pos(weather, draw_context)
	if renderer != null and renderer.has_method("draw"):
		if _method_accepts_argument_count(renderer, "draw", 4):
			renderer.draw(weather, canvas, shake_offset, effect_lod_scale)
		else:
			renderer.draw(weather, canvas, shake_offset)
	elif weather != null and weather.has_method("draw"):
		if _method_accepts_argument_count(weather, "draw", 3):
			weather.draw(canvas, shake_offset, effect_lod_scale)
		else:
			weather.draw(canvas, shake_offset)


func should_draw_weather(registry: Object, draw_context: Dictionary = {}) -> bool:
	return _should_draw_weather_instance(_get_weather(registry), draw_context)


func debug_cycle_weather_event(owner: Object, registry: Object) -> Dictionary:
	var weather: Object = _get_weather(registry)
	if weather == null or not weather.has_method("debug_cycle_weather_event"):
		return {"handled": false}
	var result: Dictionary = weather.debug_cycle_weather_event(owner, registry)
	_release_rift_ball_if_closed(weather, owner, registry)
	return result


func debug_force_weather_event(weather_type: String, owner: Object, registry: Object) -> Dictionary:
	var weather: Object = _get_weather(registry)
	if weather == null or not weather.has_method("debug_force_weather_event"):
		return {"handled": false}
	var result: Variant = weather.debug_force_weather_event(weather_type, owner, registry)
	var result_dict: Dictionary = result if result is Dictionary else {"handled": true}
	_release_rift_ball_if_closed(weather, owner, registry)
	if bool(result_dict.get("started", false)):
		_arm_baal_boots_if_needed(owner, registry, weather)
	return result_dict


# 본 공 자리를 넘겨받은 틈의 공 표지는 본 공 렌더러와 같은 보간 위치에 그린다(본 공 그리기 컨텍스트 = 이
# 그리기 컨텍스트). 물리 위치에 그리면 고주사율에서 표지가 공보다 한 물리 프레임 뒤처진다.
func _sync_rift_main_render_pos(weather: Object, draw_context: Dictionary) -> void:
	if weather == null or not weather.has_method("get_rift_state"):
		return
	var rift: Object = weather.get_rift_state()
	if rift == null or int(rift.main_index) < 0:
		return
	var ball_pos: Variant = draw_context.get("ball_pos", null)
	if not (ball_pos is Vector2):
		return
	rift.set_main_render_pos(BallRenderInterpolation.get_render_ball_pos(draw_context, ball_pos))


# 디버그 전환이 날고 있던 혼란의 틈을 닫았으면 주차한 본 공을 서브 대기로 되돌린다(라운드에 공이 0개로 남지 않게).
func _release_rift_ball_if_closed(weather: Object, owner: Object, registry: Object) -> void:
	if not _rift_bridge.parked:
		return
	if weather != null and weather.has_method("is_rift_barrage_active") and bool(weather.is_rift_barrage_active()):
		return
	_rift_bridge.release_parked_ball(owner, registry)


func _arm_baal_boots_if_needed(owner: Object, registry: Object, weather: Object) -> void:
	if weather == null or not weather.has_method("is_weather_active") or not bool(weather.is_weather_active()):
		return
	if not weather.has_method("get_weather_type"):
		return
	var mythic_runtime: Object = _get_instance(registry, "mythic_item_runtime")
	if mythic_runtime != null and mythic_runtime.has_method("on_weather_round_start"):
		mythic_runtime.on_weather_round_start(owner, registry, str(weather.get_weather_type()))


func _get_weather(registry: Object) -> Object:
	return _get_instance(registry, "weather_event_state")


func _get_instance(registry: Object, key: String) -> Object:
	if registry == null or not registry.has_method("get_instance"):
		return null
	return registry.get_instance(key)


func _should_draw_weather_instance(weather: Object, draw_context: Dictionary) -> bool:
	if _should_skip_blank_context_weather(weather, draw_context):
		return false
	if not _has_visible_weather_effects(weather):
		return false
	return true


func _has_visible_weather_effects(weather: Object) -> bool:
	if weather == null:
		return false
	if weather.has_method("has_visible_effects"):
		return bool(weather.has_visible_effects())
	var checked_visibility := false
	if weather.has_method("get_weather_context"):
		var context_value: Variant = weather.get_weather_context()
		if context_value is Dictionary:
			checked_visibility = true
			var context: Dictionary = context_value
			if bool(context.get("active", false)):
				return true
			if float(context.get("warning_timer_frames", 0.0)) > 0.0 or float(context.get("end_timer_frames", 0.0)) > 0.0:
				return true
			if bool(context.get("sand_dissolving", false)) or float(context.get("sand_total_depth", 0.0)) > 0.5:
				return true
	if weather.has_method("is_weather_active"):
		checked_visibility = true
		if bool(weather.is_weather_active()):
			return true
	if weather.has_method("get_render_particles"):
		checked_visibility = true
		var particles_value: Variant = weather.get_render_particles()
		if particles_value is Array and not particles_value.is_empty():
			return true
	if weather.has_method("get_sand_total_depth"):
		checked_visibility = true
		if float(weather.get_sand_total_depth()) > 0.5:
			return true
	return not checked_visibility


func _should_skip_blank_context_weather(_weather: Object, draw_context: Dictionary) -> bool:
	if not _has_explicit_weather_draw_context(draw_context):
		return false
	if bool(draw_context.get("weather_event_active", false)) or bool(draw_context.get("weather_active", false)):
		return false
	if str(draw_context.get("weather_type", "")).strip_edges() != "":
		return false
	var context_value: Variant = draw_context.get("weather_event_context", {})
	if context_value is Dictionary:
		var weather_context: Dictionary = context_value
		if bool(weather_context.get("active", false)):
			return false
		if str(weather_context.get("type", "")).strip_edges() != "":
			return false
	return true


func _has_explicit_weather_draw_context(draw_context: Dictionary) -> bool:
	return (
		draw_context.has("weather_event_active")
		or draw_context.has("weather_active")
		or draw_context.has("weather_type")
		or draw_context.has("weather_event_context")
	)


func _method_accepts_argument_count(target: Object, method_name: String, arg_count: int) -> bool:
	if target == null:
		return false
	var cache_key := _get_method_acceptance_cache_key(target, method_name, arg_count)
	if _method_accepts_argument_count_cache.has(cache_key):
		return bool(_method_accepts_argument_count_cache[cache_key])
	for method_info in target.get_method_list():
		if not (method_info is Dictionary):
			continue
		if str(method_info.get("name", "")) != method_name:
			continue
		var args_count: int = 0
		var args_value: Variant = method_info.get("args", [])
		if args_value is Array:
			args_count = args_value.size()
		var default_count: int = 0
		var default_value: Variant = method_info.get("default_args", [])
		if default_value is Array:
			default_count = default_value.size()
		var required_count: int = maxi(0, args_count - default_count)
		var accepts := arg_count >= required_count and arg_count <= args_count
		_method_accepts_argument_count_cache[cache_key] = accepts
		return accepts
	_method_accepts_argument_count_cache[cache_key] = false
	return false


func _get_method_acceptance_cache_key(target: Object, method_name: String, arg_count: int) -> String:
	return "%d:%s:%d" % [target.get_instance_id(), method_name, arg_count]
