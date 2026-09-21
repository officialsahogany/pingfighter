extends RefCounted
const Field := preload("res://scripts/stages/stage2/stage2_playfield_geometry.gd")

const Stage2AudioRouter := preload("res://scripts/stages/stage2/stage2_audio_router.gd")
const Stage2CrisisRockWallPayloadFactory := preload("res://scripts/stages/stage2/stage2_crisis_rock_wall_payload_factory.gd")
const Stage2QuakeRockDropState := preload("res://scripts/stages/stage2/stage2_quake_rock_drop_state.gd")
const Stage2QuakeRockPayloadFactory := preload("res://scripts/stages/stage2/stage2_quake_rock_payload_factory.gd")
const Stage2QuakeRockSpawnFactory := preload("res://scripts/stages/stage2/stage2_quake_rock_spawn_factory.gd")
const Stage2TunnelBurstRockPayloadFactory := preload("res://scripts/stages/stage2/stage2_tunnel_burst_rock_payload_factory.gd")

const MAX_ROCKS := 8
const ROCK_LIFE_SEC := -1.0
const QUAKE_ROCK_DROP_HEIGHT := 185.0
const QUAKE_ROCK_DROP_TIME_SEC := 0.42
const QUAKE_ROCK_DROP_STAGGER_SEC := 0.07
const QUAKE_ROCK_LAND_FLASH_SEC := 0.34
const QUAKE_ROCK_SIZE_SCALE := 0.50
const CRISIS_ROCK_WALL_Y_MIN := 12.0
const CRISIS_ROCK_WALL_Y_MID := 29.0
const CRISIS_ROCK_WALL_Y_MAX := 46.0
const CRISIS_WALL_CENTER_X := Field.Policy.DEFAULT_PLAYFIELD_WIDTH * 0.5
const QUAKE_SPAWN_LEAF_STRENGTH := 0.28
const CRISIS_SPAWN_LEAF_STRENGTH := 0.90
const EXPIRE_LEAF_STRENGTH := 0.70
const LAND_LEAF_STRENGTH := 0.72
# 피드백28 B6(2026-09-17): 땅굴파기 바위 4~5개 → 8개(MAX_ROCKS 와 같다; 남은 슬롯만큼 줄어든다).
const TUNNEL_BURST_ROCK_COUNT_MIN := 8
const TUNNEL_BURST_ROCK_COUNT_MAX := 8
# 바위를 좀더 미리 흩뿌리기(사용자 2026-09-22): 8개가 0.35초에 걸쳐 나가던 것을 0.14초 안에 다 던진다.
# 비행 시간(payload factory FLIGHT_*)과 합쳐 마지막 바위도 굴 파기(TUNNEL_DIG_SEC 0.5초)가 끝나기
# 전에 착지해, 보스가 땅속을 이동하는 동안 벽이 이미 서 있다.
const TUNNEL_BURST_LAUNCH_STAGGER_SEC := 0.02
const TUNNEL_BURST_HOLD_SEC := 5.0
const TUNNEL_BURST_DECAY_GAP_MIN_SEC := 0.4
const TUNNEL_BURST_DECAY_GAP_MAX_SEC := 1.0
const TUNNEL_BURST_SPAWN_LEAF_STRENGTH := 0.55

var rock_state: Object = null
var rock_query: Object = null
var ambient_state: Object = null
var water_visual_state: Object = null
var water_cannon_state: Object = null
var random_source: RandomNumberGenerator = null
var rock_visual_factory: Object = null
var rock_feedback_coordinator: Object = null
var quake_rock_payload_factory: Object = Stage2QuakeRockPayloadFactory.new()
var quake_rock_spawn_factory: Object = Stage2QuakeRockSpawnFactory.new()
var crisis_rock_wall_payload_factory: Object = Stage2CrisisRockWallPayloadFactory.new()
var tunnel_burst_rock_payload_factory: Object = Stage2TunnelBurstRockPayloadFactory.new()
var field_width := Field.Policy.DEFAULT_PLAYFIELD_WIDTH
var boss_row_offset := 0.0


func sync_playfield_context(context: Dictionary) -> void:
	field_width = Field.width(context)
	boss_row_offset = Field.boss_y(context) - Field.Policy.DEFAULT_BOSS_LANE_Y
	for factory: Object in [quake_rock_spawn_factory, crisis_rock_wall_payload_factory, tunnel_burst_rock_payload_factory]:
		if factory.has_method("set_playfield_width"):
			factory.set_playfield_width(field_width)


func configure(
	rock_state_ref: Object,
	rock_query_ref: Object,
	ambient_state_ref: Object,
	water_visual_state_ref: Object,
	water_cannon_state_ref: Object,
	random_source_ref: RandomNumberGenerator,
	rock_visual_factory_ref: Object,
	rock_feedback_coordinator_ref: Object
) -> void:
	rock_state = rock_state_ref
	rock_query = rock_query_ref
	ambient_state = ambient_state_ref
	water_visual_state = water_visual_state_ref
	water_cannon_state = water_cannon_state_ref
	random_source = random_source_ref
	rock_visual_factory = rock_visual_factory_ref
	rock_feedback_coordinator = rock_feedback_coordinator_ref


func spawn_quake_rocks(requested_count: int, deps: Dictionary = {}) -> int:
	if rock_state == null or random_source == null:
		return 0
	var rocks: Array = rock_state.rocks as Array
	var batch: Dictionary = quake_rock_spawn_factory.build_spawn_batch(
		rocks,
		requested_count,
		MAX_ROCKS,
		int(rock_state.next_id),
		random_source,
		rock_visual_factory,
		quake_rock_payload_factory,
		QUAKE_ROCK_SIZE_SCALE,
		ROCK_LIFE_SEC
	)
	var spawned_rocks: Array = batch.get("rocks", [])
	var targets: Array = batch.get("targets", [])
	for index in range(spawned_rocks.size()):
		var rock: Dictionary = spawned_rocks[index]
		var target_value: Variant = targets[index] if index < targets.size() else rock.get("target_pos", Vector2.ZERO)
		_emit_leaves(_get_vector2(target_value, Vector2.ZERO), QUAKE_SPAWN_LEAF_STRENGTH)
	rock_state.append_rocks(spawned_rocks)
	rock_state.next_id = int(batch.get("next_id", int(rock_state.next_id) + spawned_rocks.size()))
	Stage2AudioRouter.play_rock_spawn(deps)
	return spawned_rocks.size()


func spawn_crisis_rock_wall(crisis_rock_count: int, deps: Dictionary = {}) -> int:
	if rock_state == null or random_source == null:
		return 0
	if water_visual_state != null and water_visual_state.has_method("reset"):
		water_visual_state.reset()
	if water_cannon_state != null:
		if water_cannon_state.has_method("cancel"):
			water_cannon_state.cancel()
		water_cannon_state.delay = -1.0
	var rocks: Array = rock_state.rocks as Array
	var spawn_count := maxi(0, crisis_rock_count)
	for index in range(spawn_count):
		var next_rock_id: int = rock_state.claim_next_id()
		var rock: Dictionary = crisis_rock_wall_payload_factory.build_crisis_rock(
			next_rock_id,
			index,
			spawn_count,
			random_source,
			rock_visual_factory,
			CRISIS_ROCK_WALL_Y_MIN + boss_row_offset,
			CRISIS_ROCK_WALL_Y_MID + boss_row_offset,
			CRISIS_ROCK_WALL_Y_MAX + boss_row_offset,
			QUAKE_ROCK_DROP_HEIGHT,
			QUAKE_ROCK_SIZE_SCALE,
			QUAKE_ROCK_DROP_STAGGER_SEC,
			QUAKE_ROCK_DROP_TIME_SEC,
			ROCK_LIFE_SEC,
			rocks
		)
		rock_state.append_rock(rock)
	_emit_leaves(
		Vector2(field_width * 0.5, (CRISIS_ROCK_WALL_Y_MIN + CRISIS_ROCK_WALL_Y_MAX) * 0.5 + boss_row_offset),
		CRISIS_SPAWN_LEAF_STRENGTH
	)
	var skill_state: Object = deps.get("stage2_boss_skill_state", null)
	if skill_state != null and skill_state.has_method("defer_water_cannon_after_rock_spawn"):
		skill_state.defer_water_cannon_after_rock_spawn()
	Stage2AudioRouter.play_rock_spawn(deps)
	return spawn_count


func spawn_tunnel_burst_rocks(origin: Vector2, deps: Dictionary = {}) -> int:
	if rock_state == null or random_source == null:
		return 0
	var rocks: Array = rock_state.rocks as Array
	var available_slots: int = maxi(0, MAX_ROCKS - rocks.size())
	var spawn_count: int = mini(
		random_source.randi_range(TUNNEL_BURST_ROCK_COUNT_MIN, TUNNEL_BURST_ROCK_COUNT_MAX),
		available_slots
	)
	if spawn_count <= 0:
		return 0
	# Natural decay: the first rock crumbles TUNNEL_BURST_HOLD_SEC after launch and
	# the rest follow one at a time at random gaps, in a shuffled order so the
	# wall does not always collapse from the same end.
	var lifetimes: Array[float] = []
	var decay_at: float = TUNNEL_BURST_HOLD_SEC
	for index in range(spawn_count):
		if index > 0:
			decay_at += random_source.randf_range(TUNNEL_BURST_DECAY_GAP_MIN_SEC, TUNNEL_BURST_DECAY_GAP_MAX_SEC)
		lifetimes.append(decay_at)
	for index in range(lifetimes.size() - 1, 0, -1):
		var swap_index: int = random_source.randi_range(0, index)
		var swapped: float = lifetimes[index]
		lifetimes[index] = lifetimes[swap_index]
		lifetimes[swap_index] = swapped
	for index in range(spawn_count):
		var rock: Dictionary = tunnel_burst_rock_payload_factory.build_tunnel_burst_rock(
			rock_state.claim_next_id(),
			index,
			origin,
			random_source,
			rock_visual_factory,
			CRISIS_ROCK_WALL_Y_MIN + boss_row_offset,
			CRISIS_ROCK_WALL_Y_MAX + boss_row_offset,
			QUAKE_ROCK_SIZE_SCALE,
			TUNNEL_BURST_LAUNCH_STAGGER_SEC,
			lifetimes[index],
			rocks
		)
		rock_state.append_rock(rock)
	_emit_leaves(origin, TUNNEL_BURST_SPAWN_LEAF_STRENGTH)
	Stage2AudioRouter.play_rock_spawn(deps)
	return spawn_count


func advance_lifetime(rock: Dictionary, delta: float) -> bool:
	var life: float = float(rock.get("life", ROCK_LIFE_SEC))
	if life < 0.0:
		return false
	life -= max(0.0, delta)
	if life <= 0.0:
		var center: Vector2 = rock_query.get_center(rock) if rock_query != null else _get_vector2(rock.get("pos", Vector2.ZERO), Vector2.ZERO)
		_emit_leaves(center, EXPIRE_LEAF_STRENGTH)
		return true
	rock["life"] = life
	return false


func update_quake_rock_drop(rock: Dictionary, delta: float) -> bool:
	if rock_query == null:
		return false
	var target_pos: Vector2 = rock_query.get_target_pos(rock)
	var result: Dictionary = Stage2QuakeRockDropState.update_drop(
		rock,
		delta,
		target_pos,
		QUAKE_ROCK_LAND_FLASH_SEC,
		QUAKE_ROCK_DROP_TIME_SEC
	)
	var landed: bool = bool(result.get("landed", false))
	if landed:
		var land_position: Vector2 = _get_vector2(result.get("land_position", target_pos), target_pos)
		_emit_leaves(land_position, LAND_LEAF_STRENGTH)
	return landed


func _emit_leaves(center: Vector2, strength: float) -> void:
	if rock_feedback_coordinator == null or ambient_state == null or random_source == null:
		return
	rock_feedback_coordinator.emit_leaf_burst(center, strength, ambient_state, random_source)


func _get_vector2(value: Variant, fallback: Vector2) -> Vector2:
	if value is Vector2:
		return value
	return fallback
