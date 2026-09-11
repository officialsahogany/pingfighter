extends RefCounted

const Loader := preload("res://scripts/resources/project_resource_loader.gd")
const OWNED_PATH := "res://assets/ui/hud/fb24_d/owned_mugong_socket_imagegen_v1.png"
const REWARD_PATH := "res://assets/ui/hud/fb24_d/reward_upgrade_socket_imagegen_v1.png"
const REWARD_SIZE := Vector2(809, 924)
static var owned: Texture2D
static var reward: Texture2D

static func prewarm() -> void:
	if owned == null and ResourceLoader.exists(OWNED_PATH):
		owned = Loader.load_imported_texture(OWNED_PATH)
	if reward == null and ResourceLoader.exists(REWARD_PATH):
		reward = Loader.load_imported_texture(REWARD_PATH)

static func prewarm_step() -> bool:
	for path in [OWNED_PATH, REWARD_PATH]:
		if (owned if path == OWNED_PATH else reward) != null:
			continue
		var result: Dictionary = Loader.prewarm_texture_threaded_step(path)
		if not bool(result.get("done", false)):
			return false
		if path == OWNED_PATH:
			owned = result.get("texture") as Texture2D
		else:
			reward = result.get("texture") as Texture2D
	return true

static func reward_rect(cell: Rect2) -> Rect2:
	var extent := REWARD_SIZE * minf(cell.size.x / REWARD_SIZE.x, cell.size.y / REWARD_SIZE.y)
	return Rect2(cell.get_center() - extent * 0.5, extent)

static func icon_rect(cell: Rect2) -> Rect2:
	var inner := cell.grow(-6)
	var diameter := minf(inner.size.x, inner.size.y * 0.66)
	return Rect2(reward_rect(cell).get_center() - Vector2.ONE * diameter * 0.5, Vector2.ONE * diameter)

static func draw_badge_plate(canvas: Object, cell: Rect2) -> Rect2:
	# Preserve readable live rank text: reuse the approved lower plate region.
	var size := Vector2(cell.size.x * 0.9, minf(24.0, cell.size.y * 0.2))
	var rect := Rect2(Vector2(cell.get_center().x - size.x * 0.5, cell.end.y - size.y - 2.0), size)
	if reward != null:
		canvas.draw_texture_rect_region(reward, rect, Rect2(229,735,347,105))
	return rect.grow_individual(-size.x * 0.17, -size.y * 0.15, -size.x * 0.17, -size.y * 0.15)

static func draw_owned(canvas: Object, rect: Rect2, accent: Color, hovered: bool) -> bool:
	if owned == null:
		return false
	canvas.draw_texture_rect(owned, rect, false, Color(1.35,1.35,1.25) if hovered else Color.WHITE)
	if hovered:
		canvas.draw_circle(rect.get_center(), rect.size.x * 0.35, Color(accent, 0.18))
	return true

static func draw_reward(canvas: Object, cell: Rect2, accent: Color = Color.WHITE, strength: float = 0.0) -> bool:
	if reward == null:
		return false
	var rect := reward_rect(cell)
	canvas.draw_texture_rect(reward, rect, false, Color(1.0 + strength * 0.65, 1.0 + strength * 0.55, 1.0 + strength * 0.3))
	if strength > 0.0:
		canvas.draw_circle(rect.get_center(), rect.size.x * 0.39, Color(accent, 0.16 * strength))
	return true
