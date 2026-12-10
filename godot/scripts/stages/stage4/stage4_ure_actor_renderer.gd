extends RefCounted

const Assets := preload("res://scripts/stages/stage4/stage4_ure_assets.gd")
const FxHost := preload("res://scripts/stages/stage4/stage4_ure_fx_host.gd")
const BossEnragedVisual := preload("res://scripts/status/boss_enraged_visual.gd")
var fx_host: Node2D
var _last_x := INF
var _moving_until := 0.0
var _pose_key := "idle"
var _pose_started := 0.0
var _clock := 0.0
var _last_msec := 0


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and is_instance_valid(fx_host) and fx_host.get_parent() == null:
		fx_host.free()


func prewarm_assets_step() -> bool:
	if not Assets.prewarm_assets_step():
		return false
	if not is_instance_valid(fx_host):
		fx_host = FxHost.new()
		fx_host.name = "UreBitmapFx"
		fx_host.prewarm_node_pipeline()
	return true


func prewarm_assets() -> void:
	while not prewarm_assets_step():
		pass


func reset() -> void:
	_last_x = INF
	_moving_until = 0.0
	_pose_key = "idle"
	_pose_started = 0.0
	_clock = 0.0
	_last_msec = 0
	clear_transient_canvas_items()


func clear_transient_canvas_items() -> void:
	if is_instance_valid(fx_host) and fx_host.visible:
		fx_host.tear_down(false)


func draw(canvas: CanvasItem, context: Dictionary, shake: Vector2) -> void:
	var now := Time.get_ticks_msec()
	_clock += clampf(float(now - _last_msec) / 1000.0, 0.0, 0.1) if _last_msec > 0 else 0.0
	_last_msec = now
	var pos: Vector2 = context.get("boss_pos", Vector2(330.0, 25.0))
	var size: Vector2 = context.get("boss_paddle_size", Vector2(100.0, 40.0))
	if _last_x < INF and absf(pos.x - _last_x) > 0.1:
		_moving_until = _clock + 0.12
	_last_x = pos.x
	var next_pose := select_pose(context, _moving_until > _clock)
	if next_pose != _pose_key:
		_pose_key = next_pose
		_pose_started = _clock
	var interval := 0.12 if _pose_key.begins_with("walk") else (0.18 if _pose_key == "idle" else 0.075)
	var frame := int((_clock - _pose_started) / interval)
	if _pose_key in ["attack", "dash", "cast", "thunder_cast", "victory", "defeat"]:
		frame = mini(frame, 7)
	else:
		frame %= 8
	if _pose_key == "attack":
		frame = clampi(int(context.get("boss_hit_frame", frame)), 0, 7)
	elif _pose_key == "dash":
		frame = int(context.get("boss_dash_frame", frame)) % 8
	elif _pose_key == "thunder_cast":
		var udata: Dictionary = context.get("stage4_ure", {})
		var dur := maxf(0.05, float(udata.get("thunder_cast_duration", 0.9)))
		var rem := clampf(float(udata.get("thunder_cast_remaining", 0.0)), 0.0, dur)
		var prog := clampf(1.0 - rem / dur, 0.0, 0.999)
		frame = clampi(int(prog * 8.0), 0, 7)
	elif _pose_key in ["victory", "defeat"]:
		frame = clampi(int(context.get("boss_" + _pose_key + "_frame", context.get("boss_result_frame", frame))), 0, 7)
	var texture := Assets.get_texture(_pose_key)
	if texture != null:
		# Fixed source baseline across all poses; retain the original bob and
		# jumps. The drum/beaters is never horizontally mirrored.
		var feet := Vector2(pos.x + size.x * 0.5, pos.y + float(context.get("boss_hitbox_height", size.y)) + 48.0) + shake
		var draw_size := Assets.body_draw_size(_pose_key)
		var top_left := feet - Vector2(draw_size.x * 0.5, 410.0 / 512.0 * 176.0)
		BossEnragedVisual.draw_body_region(canvas, BossEnragedVisual.glow_modulate(context), texture, Rect2(top_left, draw_size), Assets.body_region(frame, _pose_key), BossEnragedVisual.body_modulate(context))
	if is_instance_valid(fx_host):
		if fx_host.get_parent() == null:
			fx_host.attach_to_canvas(canvas, true)
		fx_host.sync_state(context, shake)


static func select_pose(context: Dictionary, moving: bool = false) -> String:
	if bool(context.get("boss_defeat_active", false)):
		return "defeat"
	if bool(context.get("boss_victory_active", false)):
		return "victory"
	if float(context.get("boss_stun_timer", 0.0)) > 0.0 or bool(context.get("status_boss_stun_active", false)) or bool(context.get("active_item_boss_stun_active", false)) or bool(context.get("boss_electric_stun_active", false)) or bool(context.get("ragnarok_hammer_boss_stun_active", false)):
		return "stun"
	if bool(context.get("boss_dash_active", false)):
		return "dash"
	var data: Dictionary = context.get("stage4_ure", {})
	if float(data.get("thunder_cast_remaining", 0.0)) > 0.0:
		return "thunder_cast"
	if float(data.get("cast_remaining", 0.0)) > 0.0:
		return "cast"
	if bool(context.get("boss_hit_active", false)):
		return "attack"
	if moving or bool(context.get("boss_is_walking", false)):
		return "walk_left" if int(context.get("boss_direction", 1)) < 0 else "walk_right"
	return "idle"


func get_asset_status() -> Dictionary:
	return Assets.get_asset_status()
