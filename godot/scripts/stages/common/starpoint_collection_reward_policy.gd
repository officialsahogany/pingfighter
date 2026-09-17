extends RefCounted


static func collect_starpoint_reward(
	context: Dictionary,
	deps: Dictionary,
	use_deps_registry_fallback: bool = true
) -> bool:
	var runtime_perk_state: Object = deps.get("runtime_perk_state", null)
	if runtime_perk_state == null or not runtime_perk_state.has_method("collect_star_points"):
		return false
	var runtime_perk_catalog: Object = deps.get("runtime_perk_catalog", null)
	var owner: Object = context.get("owner", null)
	var registry: Object = context.get("registry", null)
	if registry == null and use_deps_registry_fallback:
		registry = deps.get("registry", null)
	var character_type: String = str(context.get("selected_character_type", "smasher"))
	var opened_choice := bool(runtime_perk_state.collect_star_points(1, character_type, runtime_perk_catalog, owner, registry))
	play_gain_rise(context, registry, "muhon")
	return opened_choice


# 피드백28 D2: 획득 순간 플레이어 패들 가운데에서 솟구침 연출을 튼다(등록된 표시 모듈이 없으면 무해).
static func play_gain_rise(context: Dictionary, registry: Object, kind: String) -> void:
	if registry == null or not registry.has_method("get_instance"):
		return
	var rise: Object = registry.get_instance("currency_gain_rise_state")
	if rise == null or not rise.has_method("play"):
		return
	var owner: Object = context.get("owner", null)
	var pos: Vector2 = _as_vector2(context.get("player_pos", owner.get("player_pos") if owner != null else null))
	var size: Vector2 = _as_vector2(context.get("player_paddle_size", Vector2(155.0, 50.0)))
	if size == Vector2.ZERO and owner != null:
		size = Vector2(float(owner.get("player_paddle_width")), float(owner.get("player_paddle_height")))
	rise.play(kind, pos + size * 0.5)


static func _as_vector2(value: Variant) -> Vector2:
	return value if value is Vector2 else Vector2.ZERO


static func request_owner_redraw(context: Dictionary) -> void:
	var owner: Object = context.get("owner", null)
	if owner != null and owner.has_method("queue_redraw"):
		owner.queue_redraw()
