extends RefCounted

const Layout := preload("res://scripts/hud/battle_hud_obstacle_layout.gd")
const Context := preload("res://scripts/hud/battle_hud_obstacle_context.gd")
const Geometry := preload("res://scripts/characters/hud_rope_bounce_resolver.gd")
const Reader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const Policy := preload("res://scripts/core/battle_playfield_width_policy.gd")
var layout := Layout.new()
var hud_context := Context.new()
var _key := ""
var _ropes: Array[Dictionary] = []
var _left := 0.0
var _right := 0.0
var build_count := 0

# 마지막 apply 가 계산한 플레이어 패들 가장자리 경계(왼쪽 가장자리 최소, 오른쪽 가장자리 최대).
# 아직 만든 적 없거나(760/비풀블리드) 로프가 없으면 무한대(호출자는 전장 경계만 쓴다).
func get_player_edge_bounds(paddle_width: float) -> Vector2:
	if _key.is_empty():
		return Vector2(-INF, INF)
	return Vector2(_left - paddle_width * 0.5, _right + paddle_width * 0.5)


func apply(context: Dictionary, owner: Object, registry: Object, boss: bool) -> void:
	var width := Policy.get_width(owner)
	if not Policy.is_full_bleed(width):
		return
	var paddle_width := float(context.get("boss_paddle_width" if boss else "paddle_width", 100.0 if boss else 155.0))
	var paddle_height := float(context.get("boss_hitbox_height" if boss else "paddle_height", 40.0 if boss else 50.0))
	var band := Rect2(0.0, Policy.get_boss_y(owner) if boss else Reader.get_vector2(owner, "player_pos", Vector2(0.0, Policy.get_player_lane_y(width, paddle_height))).y, width, paddle_height)
	var obstacles := layout.build_obstacles(width, 750.0, hud_context.build(owner, width, 750.0))
	var key := "%d|%s|%s" % [layout.build_count, band, paddle_width]
	if key != _key:
		_ropes = []
		_left = paddle_width * 0.5
		_right = width - paddle_width * 0.5
		for obstacle: Dictionary in obstacles:
			var span := Geometry.horizontal_span(obstacle, band)
			if span.x <= span.y:
				_ropes.append(obstacle)
				if (span.x + span.y) * 0.5 < width * 0.5:
					_left = maxf(_left, span.y + paddle_width * 0.5)
				else:
					_right = minf(_right, span.x - paddle_width * 0.5)
		_ropes.make_read_only()
		_key = key
		build_count += 1
	context["hud_ropes"] = _ropes
	if registry != null and registry.has_method("get_cached_instance"):
		context["hud_obstacle_hit_state"] = registry.get_cached_instance("hud_obstacle_hit_state")
		context["rope_audio"] = registry.get_cached_instance("game_audio")
	if boss:
		context["boss_rope_left"] = _left
		context["boss_rope_right"] = _right
	else:
		# Edge coordinates, from the same paddle-band chords used by contact.
		context["player_rope_left"] = _left - paddle_width * 0.5
		context["player_rope_right"] = _right + paddle_width * 0.5
