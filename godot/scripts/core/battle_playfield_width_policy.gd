extends RefCounted

const OwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const DEFAULT_PLAYFIELD_WIDTH := 760.0
const STAGE1_PLAYFIELD_WIDTH := 1334.0
const PLAYFIELD_HEIGHT := 750.0
const BOSS_WIDE_MOVEMENT_SCALE_MODE := "width_ratio"
const PLAYER_WIDE_MOVEMENT_SCALE := 1.5
const PLAYER_WIDE_DASH_DISTANCE_SCALE := 1.3


static func get_boss_movement_scale(width: float) -> float:
	return width / DEFAULT_PLAYFIELD_WIDTH if BOSS_WIDE_MOVEMENT_SCALE_MODE == "width_ratio" else 1.0


static func get_player_movement_scale(width: float) -> float:
	return PLAYER_WIDE_MOVEMENT_SCALE if is_full_bleed(width) else 1.0


static func get_player_dash_distance_scale(width: float) -> float:
	return PLAYER_WIDE_DASH_DISTANCE_SCALE if is_full_bleed(width) else 1.0


# Desktop presentation only; mobile retains its existing layout path.
static func is_full_bleed(width: float) -> bool:
	return width > DEFAULT_PLAYFIELD_WIDTH and not (
		OS.has_feature("mobile") or OS.has_feature("android") or OS.has_feature("ios")
	)


static func get_layout_margins_y(width: float, legacy_margin: float = 30.0) -> Vector2:
	return Vector2.ZERO if is_full_bleed(width) else Vector2(legacy_margin, legacy_margin)


static func width_for_stage(stage_id: int) -> float:
	return STAGE1_PLAYFIELD_WIDTH if stage_id == 1 else DEFAULT_PLAYFIELD_WIDTH


static func get_width(owner: Object) -> float:
	return float(OwnerReader.get_value(owner, "playfield_width", DEFAULT_PLAYFIELD_WIDTH))


static func apply_stage_entry(owner: Object) -> float:
	if owner == null:
		return DEFAULT_PLAYFIELD_WIDTH
	var width := width_for_stage(int(OwnerReader.get_value(owner, "current_stage", 1)))
	owner.set("playfield_width", width)
	return width


static func sync_frame(owner: Object, registry: Object) -> float:
	var width := get_width(owner)
	if owner == null or registry == null or not registry.has_method("get_cached_instance"):
		return width
	# A lookup only: never instantiate the Tower flow in a draw/physics frame.
	var flow: Object = registry.get_cached_instance("tower_ascent_flow_owner")
	if flow == null or not flow.has_method("is_active") or not flow.is_active():
		return width
	var phase: String = str(flow.get_phase_name())
	if phase == "MAP_OVERLAY":
		return width
	var next_width := DEFAULT_PLAYFIELD_WIDTH
	if phase in ["COMBAT", "MAP_TRANSITION", "ROUTE_AIM"]:
		next_width = width_for_stage(int(OwnerReader.get_value(owner, "current_stage", 1)))
	if width != next_width:
		owner.set("playfield_width", next_width)
	return next_width
