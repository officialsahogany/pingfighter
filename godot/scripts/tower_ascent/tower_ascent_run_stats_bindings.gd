extends RefCounted

# One boundary lookup, then callbacks only. Weak references avoid registry/flow cycles.
const CharacterContext := preload("res://scripts/characters/runtime_perk_character_context.gd")
var _context := CharacterContext.new()
var _flow: WeakRef
var _ball: WeakRef
var _skill: WeakRef
var character_type := "smasher"


func bind_battle(flow: Object, registry: Object, owner: Object) -> void:
	clear()
	if registry == null or not registry.has_method("get_cached_instance"):
		return
	_flow = weakref(flow)
	character_type = _context.get_owner_character_type(owner)
	var ball: Object = registry.get_cached_instance("ball_intensity")
	if ball != null and ball.has_method("set_player_contact_listener"):
		_ball = weakref(ball)
		ball.set_player_contact_listener(Callable(self, "_ball_hit"))
	var key := _context.get_skill_state_key(character_type)
	var skill: Object = registry.get_cached_instance(key) if not key.is_empty() else null
	if skill != null and skill.has_method("set_use_listener"):
		_skill = weakref(skill)
		skill.set_use_listener(Callable(self, "_chosik_use"))
		skill.set_use_refund_listener(Callable(self, "_chosik_refund"))


func clear() -> void:
	var ball: Object = _ball.get_ref() if _ball != null else null
	var skill: Object = _skill.get_ref() if _skill != null else null
	if ball != null:
		ball.set_player_contact_listener(Callable())
	if skill != null:
		skill.set_use_listener(Callable())
		skill.set_use_refund_listener(Callable())
	_ball = null
	_skill = null
	_flow = null


func _ball_hit() -> void:
	var flow: Object = _flow.get_ref() if _flow != null else null
	if flow != null:
		flow.record_player_ball_hit()


func _chosik_use(id: String) -> void:
	var flow: Object = _flow.get_ref() if _flow != null else null
	if flow != null:
		flow.record_chosik_use(id)


func _chosik_refund(id: String) -> void:
	var flow: Object = _flow.get_ref() if _flow != null else null
	if flow != null:
		flow.refund_chosik_use(id)
