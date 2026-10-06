extends SceneTree

# Stage 1 Dalji high-frame battle sprites (HF-D, 2026-09-28): declared grids,
# imported (VRAM-compressed) residency, the resource keys other owners read,
# pose priority, clocks and progress, result reactions, the turn twirl, one draw
# geometry, the paengi cord anchor and its face clearance, variant isolation and no
# loading during draw.

const DaljiHighframe := preload("res://scripts/stages/stage1/stage1_dalji_highframe_renderer.gd")
const Stage1BossActorRenderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const Stage1DaljiSpinningTopRenderer := preload("res://scripts/stages/stage1/stage1_dalji_spinning_top_renderer.gd")
const DaljiSpinningTopState := preload("res://scripts/stages/stage1/stage1_dalji_spinning_top_skill_state.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")
const SpriteContextBuilder := preload("res://scripts/core/battle_update_effects_sprite_context_builder.gd")
const DefeatContinueVisualProjection := preload("res://scripts/core/defeat_continue_visual_projection.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")

const STEP := 1.0 / 60.0
const DALJI_ONLY_KEYS := [
	"boss_dalji_dash_left_sheet",
	"boss_dalji_victory_reaction_sheet",
	"boss_dalji_victory_loop_sheet",
	"boss_dalji_defeat_reaction_sheet",
	"boss_dalji_defeat_slump_sheet",
	"boss_dalji_defeat_loop_sheet",
]
# Face outlines of the paengi cells in 320 px runtime-cell coords: the convex hull of the skin
# of every cell of a phase, read off the packed sheet (windup cells 0-4, swing and strike 5-7,
# the stick held across the chest 8-23).
const PAENGI_FACE_WINDUP := [
	Vector2(142, 125), Vector2(146, 121), Vector2(163, 111), Vector2(194, 125), Vector2(195, 133), Vector2(189, 149),
	Vector2(177, 154), Vector2(165, 155), Vector2(159, 154), Vector2(149, 149), Vector2(144, 144), Vector2(142, 137),
]
const PAENGI_FACE_SWING := [
	Vector2(150, 130), Vector2(171, 114), Vector2(200, 127), Vector2(199, 145), Vector2(196, 150), Vector2(192, 153),
	Vector2(183, 156), Vector2(169, 156), Vector2(155, 150), Vector2(151, 146),
]
const PAENGI_FACE_HELD := [
	Vector2(158, 153), Vector2(143, 146), Vector2(138, 135), Vector2(138, 125), Vector2(149, 109), Vector2(158, 109),
	Vector2(190, 126), Vector2(186, 146), Vector2(172, 153),
]

var _failures: Array[String] = []


func _init() -> void:
	_verify_grids()
	_verify_resource_contract()
	_verify_priority()
	_verify_clocks()
	_verify_results()
	_verify_turn()
	_verify_geometry_and_cord()
	_verify_paengi_cord_clears_face()
	_verify_variant_isolation()
	_verify_no_load_in_draw()
	if _failures.is_empty():
		print("stage1_dalji_highframe_sprite_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		print("stage1_dalji_highframe_sprite_smoke: FAILED %d" % _failures.size())
		quit(1)


func _renderer() -> Object:
	var renderer: Object = DaljiHighframe.new()
	renderer.prewarm_assets()
	return renderer


# Runs first in a fresh process, so the renderer's own prewarm is the first reader.
func _verify_grids() -> void:
	for key in DaljiHighframe.POSE_KEYS:
		_expect(ProjectResourceLoader.get_cached_texture(str(DaljiHighframe.POSE_PATHS.get(key, ""))) == null, "precondition: %s should not be resident before the renderer prewarm" % key)
	var renderer := _renderer()
	_expect(DaljiHighframe.POSE_KEYS.size() == DaljiHighframe.MOTION_GRIDS.size(), "every declared grid should belong to a pose key")
	for key in DaljiHighframe.POSE_KEYS:
		var grid: Vector3i = DaljiHighframe.MOTION_GRIDS.get(key, Vector3i.ZERO)
		var path := str(DaljiHighframe.POSE_PATHS.get(key, ""))
		var texture: Texture2D = renderer._resident_texture(str(key))
		_expect(texture != null, "%s sheet should be resident after prewarm (%s)" % [key, path])
		if texture == null:
			continue
		_expect(not (texture is ImageTexture), "%s should hold the imported VRAM-compressed sheet, not a raw PNG ImageTexture (%s)" % [key, texture.get_class()])
		_expect(grid.x > 0 and grid.y > 0 and grid.z > grid.x * (grid.y - 1) and grid.z <= grid.x * grid.y, "%s grid %s should have no empty trailing row" % [key, grid])
		# Every distinct native frame of the span; the slump keeps 8 (the rest are holds).
		_expect(grid.z >= 8, "%s should carry at least 8 distinct cells, got %d" % [key, grid.z])
		_expect(texture.get_size() == Vector2(grid.x, grid.y) * DaljiHighframe.SOURCE_CELL_SIZE, "%s sheet should be its declared grid of 320 px cells, got %s" % [key, texture.get_size()])
		_expect(path.ends_with("_%dx%d.png" % [grid.x, grid.y]), "%s file name should carry its grid" % key)
		var last_rect: Rect2 = renderer._get_cell_rect(texture, str(key), grid.z - 1)
		_expect(Rect2(Vector2.ZERO, texture.get_size()).encloses(last_rect) and last_rect.size == Vector2(320.0, 320.0), "%s last cell should lie inside the sheet" % key)
	var status: Dictionary = renderer.get_asset_status()
	for key in DaljiHighframe.POSE_KEYS:
		_expect(bool(status.get(key, false)), "%s should report resident" % key)


func _key(renderer: Object, context: Dictionary) -> String:
	return str(renderer._select_pose(context).get("key", ""))


func _frame(renderer: Object, context: Dictionary) -> int:
	return int(renderer._select_pose(context).get("frame", -1))


func _verify_priority() -> void:
	var boss := _renderer()
	var everything := {
		"boss_defeat_active": true, "boss_victory_active": true, "active_item_boss_stun_active": true,
		"boss_whip_post_stun_active": true, "boss_dash_active": true, "boss_paengi_top_whip_active": true,
		"boss_whip_active": true, "boss_hit_active": true, "boss_is_walking": true,
	}
	var order := [
		["boss_defeat_active", "defeat"],
		["boss_victory_active", "victory"],
		["active_item_boss_stun_active", "stun"],
		["boss_whip_post_stun_active", "stun"],
		["boss_dash_active", "dash_right"],
		["boss_paengi_top_whip_active", "paengi"],
		["boss_whip_active", "whip"],
		["boss_hit_active", "hit"],
	]
	var context := everything.duplicate()
	for step in order:
		_expect(_key(boss, context) == str(step[1]), "with %s set, the pose should be %s (got %s)" % [step[0], step[1], _key(boss, context)])
		context.erase(step[0])
	_expect(_key(boss, {}) == "idle", "a stationary Dalji should breathe in the idle loop")
	for stun_key in ["status_boss_stun_active", "ragnarok_hammer_boss_stun_active", "boss_electric_stun_active"]:
		_expect(_key(boss, {stun_key: true, "boss_dash_active": true, "boss_hit_active": true}) == "stun", "%s should win over dash and ball contact" % stun_key)
	_expect(_key(boss, {"boss_dash_active": true, "boss_dash_direction": -1}) == "dash_left", "a leftward dash should use its own sheet without runtime flip")
	_expect(_key(boss, {"boss_dash_active": true, "boss_dash_direction": 1}) == "dash_right", "a rightward dash should use the right sheet")


func _verify_clocks() -> void:
	var walker := _renderer()
	walker._update_motion_state(STEP, 300.0, {})
	for index in range(12):
		walker._update_motion_state(STEP, 304.0 + float(index) * 4.0, {"boss_sprite_frame": 0})
	var stride: Dictionary = walker._select_pose({"boss_sprite_frame": 0})
	_expect(str(stride.get("key", "")) == "walk_right", "rightward travel should run on the right sheet")
	var walk_count: int = DaljiHighframe.MOTION_GRIDS["walk_right"].z
	var expected := int(floor(12.0 * STEP / DaljiHighframe.WALK_CYCLE_SEC * float(walk_count))) % walk_count
	_expect(expected > 0 and int(stride.get("frame", -1)) == expected, "the run should follow the renderer clock, not the shared boss_sprite_frame")
	var striker := _renderer()
	var hit_count: int = DaljiHighframe.MOTION_GRIDS["hit"].z
	_expect(_frame(striker, {"boss_hit_active": true, "boss_hit_progress": 0.5, "boss_hit_frame": 1}) == int(floor(0.5 * hit_count)), "a published hit progress should pick its cell directly")
	var anticipated := {"boss_hit_active": true, "boss_hit_frame": 4}
	striker._update_motion_state(STEP, 300.0, anticipated)
	_expect(_frame(striker, anticipated) == int(floor(4.0 / 8.0 * hit_count)), "an anticipated strike starting at step 4 should open on its matching cell")
	for index in range(3):
		striker._update_motion_state(STEP, 300.0, anticipated)
	_expect(_frame(striker, anticipated) > int(floor(4.0 / 8.0 * hit_count)), "cells should keep moving inside a 0.075 s contact step")
	var dasher := _renderer()
	var dash_count: int = DaljiHighframe.MOTION_GRIDS["dash_right"].z
	_expect(_frame(dasher, {"boss_dash_active": true, "boss_dash_direction": 1, "boss_dash_progress": 0.999, "boss_dash_frame": 3}) == dash_count - 1, "dash progress should reach the last cell")
	var dash_left_count: int = DaljiHighframe.MOTION_GRIDS["dash_left"].z
	_expect(_frame(dasher, {"boss_dash_active": true, "boss_dash_direction": -1, "boss_dash_progress": 0.5}) == int(floor(0.5 * dash_left_count)), "the left dash should run on its own cell count")
	var paengi_count: int = DaljiHighframe.MOTION_GRIDS["paengi"].z
	var paengi_mid := {"boss_paengi_top_whip_active": true, "boss_paengi_top_whip_frame": 0, "stage1_spinning_top_whip_timer": 18.0}
	_expect(_frame(dasher, paengi_mid) == int(floor(0.5 * paengi_count)), "the continuous whip timer should drive the paengi cell")
	var paengi_step := {"boss_paengi_top_whip_active": true, "boss_paengi_top_whip_frame": 24}
	_expect(_frame(dasher, paengi_step) == int(floor(24.0 / 32.0 * paengi_count)), "without the timer the 32-step frame should drive the paengi cell")
	var whip_count: int = DaljiHighframe.MOTION_GRIDS["whip"].z
	_expect(_frame(dasher, {"boss_whip_active": true, "boss_whip_deactivation_angle_degrees": 180.0}) == int(floor(0.5 * whip_count)), "half a sangmo turn should show the half-turn cell")
	_expect(_frame(dasher, {"boss_whip_active": true, "boss_whip_deactivation_angle_degrees": 360.0}) == 0, "a full sangmo turn should wrap to the first cell")
	var dizzy := _renderer()
	var post := {"boss_whip_post_stun_active": true, "boss_whip_post_stun_frame": 4}
	dizzy._update_motion_state(STEP, 300.0, post)
	var stun_count: int = DaljiHighframe.MOTION_GRIDS["stun"].z
	_expect(_frame(dizzy, post) == int(floor(4.0 / 8.0 * stun_count)), "the post-whip stun should follow its published step")
	for index in range(12):
		dizzy._update_motion_state(STEP, 300.0, post)
	_expect(_frame(dizzy, post) > int(floor(4.0 / 8.0 * stun_count)), "the renderer clock should keep the dizzy cells moving inside a published step")
	var stunned := _renderer()
	var stun := {"active_item_boss_stun_active": true}
	for index in range(30):
		stunned._update_motion_state(STEP, 300.0, stun)
	_expect(_frame(stunned, stun) > 0, "an item stun should sway on the renderer clock")
	stunned._update_motion_state(STEP, 300.0, {})
	stunned._update_motion_state(STEP, 300.0, stun)
	_expect(_frame(stunned, stun) == 0, "a new stun should restart the sway from its first cell")


func _verify_results() -> void:
	var boss := _renderer()
	var burst: Dictionary = boss._select_pose({"boss_victory_active": true, "boss_result_elapsed": 0.7})
	_expect(str(burst.get("key", "")) == "victory", "a won point should first play the victory reaction")
	var loop: Dictionary = boss._select_pose({"boss_victory_active": true, "boss_result_elapsed": DaljiHighframe.RESULT_ONCE_SEC + 0.2})
	_expect(str(loop.get("key", "")) == "victory_loop", "after the reaction a won point should keep gloating on the loop")
	var point_loss: Dictionary = boss._select_pose({"boss_defeat_active": true, "boss_result_elapsed": ScoreboardState.SCOREBOARD_TOTAL_DURATION})
	_expect(str(point_loss.get("key", "")) == "defeat", "a lost point should stay standing through the whole scoreboard")
	var slump_start := DaljiHighframe.MATCH_DEFEAT_SLUMP_DELAY_SEC
	_expect(str(boss._select_pose({"boss_defeat_active": true, "boss_result_elapsed": slump_start + 0.4}).get("key", "")) == "defeat_slump", "only the longer match-end loot phase should reach the slump")
	_expect(str(boss._select_pose({"boss_defeat_active": true, "boss_result_elapsed": slump_start + DaljiHighframe.RESULT_ONCE_SEC + 0.5}).get("key", "")) == "defeat_loop", "after the slump Dalji should sulk on the loop")
	var clocked := _renderer()
	for index in range(40):
		clocked._update_motion_state(STEP, 300.0, {"boss_victory_active": true})
	_expect(str(clocked._select_pose({"boss_victory_active": true}).get("key", "")) == "victory", "without a published clock the renderer clock should drive the reaction")
	_expect(_frame(clocked, {"boss_victory_active": true}) > 0, "the reaction should advance on the renderer clock")
	clocked._update_motion_state(STEP, 300.0, {"boss_defeat_active": true})
	_expect(_frame(clocked, {"boss_defeat_active": true}) == 0, "a new result should restart the reaction from its first cell")


func _verify_turn() -> void:
	var turner := _renderer()
	turner._update_motion_state(STEP, 300.0, {})
	for index in range(8):
		turner._update_motion_state(STEP, 304.0 + float(index) * 4.0, {})
	_expect(_key(turner, {}) == "walk_right", "rightward travel should run without a turn")
	for index in range(8):
		turner._update_motion_state(STEP, 332.0 - float(index + 1) * 4.0, {})
	_expect(_key(turner, {}) == "turn", "a held leftward reversal should play the twirl")
	for index in range(40):
		turner._update_motion_state(STEP, 300.0 - float(index) * 4.0, {})
	_expect(_key(turner, {}) == "walk_left", "after the twirl Dalji should run on the left sheet")
	var flicker := _renderer()
	flicker._update_motion_state(STEP, 300.0, {})
	flicker._update_motion_state(STEP, 304.0, {})
	for index in range(3):
		flicker._update_motion_state(STEP, 300.0 - float(index) * 4.0, {})
	_expect(_key(flicker, {}) != "turn", "a reversal shorter than the hold should not twirl")
	var dasher := _renderer()
	dasher._update_motion_state(STEP, 300.0, {})
	dasher._update_motion_state(STEP, 304.0, {})
	for index in range(10):
		dasher._update_motion_state(STEP, 296.0 - float(index) * 8.0, {"boss_dash_active": true})
	dasher._update_motion_state(STEP, 200.0, {})
	_expect(_key(dasher, {}) == "walk_left", "a reversal hidden by a dash should re-face silently without a late twirl")


func _dalji_context() -> Dictionary:
	return {
		"current_stage": 1,
		"stage1_boss_variant": "dalji",
		"boss_pos": Vector2(617.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_hitbox_height": 40.0,
	}


func _verify_resource_contract() -> void:
	var resources: Object = BattleResources.new()
	var specs: Array = resources.call("_get_stage1_dalji_boss_texture_specs", true)
	var spec_paths := {}
	for spec: Dictionary in specs:
		spec_paths[str(spec.get("path", ""))] = spec.get("keys", [])
		# The loader cache is shared with the renderer and the first reader wins.
		_expect(bool(spec.get("prefer_imported", false)), "Dalji spec %s should read the imported VRAM-compressed sheet" % str(spec.get("keys", [])))
	for key in DaljiHighframe.POSE_KEYS:
		var path := str(DaljiHighframe.POSE_PATHS.get(key, ""))
		_expect(spec_paths.has(path), "battle_resources Dalji specs should make the %s sheet resident at stage entry" % key)
	var result_specs: Variant = resources.call("_get_result_texture_specs", "smasher", 1, {"player_defeat_active": true, "boss_victory_active": true})
	var portal_specs := 0
	for spec_value in result_specs if result_specs is Array else []:
		if spec_value is Dictionary and ((spec_value as Dictionary).get("keys", []) as Array).has("boss_victory_sheet"):
			portal_specs += 1
			_expect(str((spec_value as Dictionary).get("path", "")) == BattleBossSpritePaths.DALJI_BOSS_VICTORY_PATH, "the Stage 1 continue portal spec should name the Dalji portal sheet")
			_expect(bool((spec_value as Dictionary).get("prefer_imported", false)), "the Stage 1 continue portal spec should read the imported sheet")
	_expect(portal_specs == 1, "Stage 1 result prewarm should expose one continue portal spec, got %d" % portal_specs)
	var jobs: Array = resources.get_transition_texture_prewarm_jobs({"current_stage": 1, "selected_character_type": "smasher"})
	var job_imported := {}
	for job: Dictionary in jobs:
		job_imported[str(job.get("path", ""))] = bool(job.get("prefer_imported", false))
	for key in DaljiHighframe.POSE_KEYS:
		var path := str(DaljiHighframe.POSE_PATHS.get(key, ""))
		_expect(bool(job_imported.get(path, false)), "the menu-idle transition prewarm should warm the imported %s sheet" % key)

	# Stage entry must be the first reader here: drop what the grid leg made resident
	# so a raw-PNG spec could not hide behind an already imported sheet.
	var dalji_paths: Array[String] = [BattleBossSpritePaths.DALJI_BOSS_VICTORY_PATH]
	for key in DaljiHighframe.POSE_KEYS:
		dalji_paths.append(str(DaljiHighframe.POSE_PATHS.get(key, "")))
	for path in dalji_paths:
		ProjectResourceLoader.evict_cached_texture(path)
		_expect(not ResourceLoader.has_cached(path), "precondition: %s should not stay resident before stage entry" % path.get_file())
	var textures: Dictionary = resources.load_all({
		"current_stage": 1,
		"include_result_sheets": true,
		"include_all_stages": false,
		"include_all_characters": false,
		"selected_character_type": "smasher",
	})
	for key in DaljiHighframe.POSE_KEYS:
		var cached := ProjectResourceLoader.get_cached_texture(str(DaljiHighframe.POSE_PATHS.get(key, "")))
		_expect(cached != null and not (cached is ImageTexture), "stage entry should leave the imported %s sheet resident for the renderer" % key)
	var sprite_context: Dictionary = SpriteContextBuilder.new().build_context(textures, "smasher")
	_expect(int(sprite_context.get("boss_hit_frame_count", 0)) == 8, "the non-square Dalji contact sheet should keep the shared 8-step contact clock")
	_expect(is_equal_approx(float(sprite_context.get("boss_hit_frame_speed", 0.0)), 0.075), "the Dalji contact clock should keep 0.075 s steps")
	_expect(bool(sprite_context.get("boss_has_hit_sprite", false)), "Dalji should keep a contact sheet for the anticipated strike")
	_expect(int(sprite_context.get("boss_sprite_frame_count", 0)) == 16, "the shared walk counter should keep its 16-frame contract")
	var attack: Texture2D = textures.get("boss_attack_sheet", null)
	_expect(attack != null and attack.get_width() != attack.get_height(), "boss_attack_sheet should stay non-square")
	_expect(attack == textures.get("boss_hit_sprite_sheet", null), "the legacy contact alias should point at the same sheet")
	_expect(textures.get("boss_hit_sprite_sheet", null) != textures.get("boss_stun_sheet", null), "ball contact must not alias stun")
	var run_grid: Vector3i = DaljiHighframe.MOTION_GRIDS["walk_right"]
	_expect(DaljiHighframe.MOTION_GRIDS["walk_left"] == run_grid, "the left run should share the right run's grid")
	for side in ["left", "right"]:
		var walk: Texture2D = textures.get("boss_walk_%s_sheet" % side, null)
		var expected_path := BattleBossSpritePaths.DALJI_BOSS_WALK_LEFT_PATH if side == "left" else BattleBossSpritePaths.DALJI_BOSS_WALK_RIGHT_PATH
		_expect(walk != null and walk.resource_path == expected_path, "boss_walk_%s_sheet should hold the Dalji high-frame run (the victory highlight replays it on the Dalji grid)" % side)
		_expect(walk != null and walk.get_size() == Vector2(run_grid.x, run_grid.y) * DaljiHighframe.SOURCE_CELL_SIZE, "boss_walk_%s_sheet should be the declared run grid of 320 px cells" % side)
	# The left run is the per-cell mirror of the right run, baked, never a runtime flip.
	var left_image := Image.load_from_file(ProjectSettings.globalize_path(BattleBossSpritePaths.DALJI_BOSS_WALK_LEFT_PATH))
	var right_image := Image.load_from_file(ProjectSettings.globalize_path(BattleBossSpritePaths.DALJI_BOSS_WALK_RIGHT_PATH))
	_expect(left_image != null and right_image != null and not left_image.is_empty() and not right_image.is_empty(), "the run source sheets should decode")
	if left_image != null and right_image != null and not left_image.is_empty() and not right_image.is_empty():
		for cell: int in [0, floori(run_grid.z / 5.0), floori(run_grid.z * 2 / 5.0), floori(run_grid.z * 3 / 5.0), floori(run_grid.z * 4 / 5.0), run_grid.z - 1]:
			var rect := Rect2i(Vector2i(cell % run_grid.x, floori(float(cell) / float(run_grid.x))) * 320, Vector2i(320, 320))
			var left_cell := left_image.get_region(rect)
			var right_cell := right_image.get_region(rect)
			right_cell.flip_x()
			_expect(_mean_abs_diff(left_cell, right_cell) < 1.0, "left run cell %d should be the per-cell mirror of the right run cell" % cell)
	var portal: Texture2D = textures.get("boss_victory_sheet", null)
	_expect(portal != null and portal.resource_path == BattleBossSpritePaths.DALJI_BOSS_VICTORY_PATH, "the continue screen should read the Dalji portal sheet")
	_expect(portal != null and not (portal is ImageTexture), "the continue portal should be the imported sheet")
	if portal != null:
		_expect(portal.get_size() == Vector2(4.0 * 288.0, 2.0 * 384.0), "the continue portal should be 4x2 cells of 288x384")
		var cell_size := portal.get_size() / Vector2(4.0, 2.0)
		_expect(DefeatContinueVisualProjection.get_boss_victory_source_rect(portal.get_size(), 1, 7) == Rect2(Vector2(3.0, 1.0) * cell_size, cell_size), "the continue screen should slice the portal as its 4x2 grid")
	# Switching the Stage 1 variant must not leave Dalji-only sheets behind.
	var gaksi_textures: Dictionary = resources.load_all({
		"current_stage": 1,
		"stage1_boss_variant": "gaksital",
		"include_result_sheets": true,
		"include_all_stages": false,
		"include_all_characters": false,
		"selected_character_type": "smasher",
	})
	for key in DALJI_ONLY_KEYS:
		_expect(not gaksi_textures.has(key), "a Gaksital stage entry should clear %s" % key)
	var gaksi_walk: Texture2D = gaksi_textures.get("boss_walk_right_sheet", null)
	_expect(gaksi_walk != null and gaksi_walk.resource_path == BattleBossSpritePaths.GAKSITAL_BOSS_WALK_RIGHT_PATH, "a Gaksital stage entry should hold her own run sheet")


func _mean_abs_diff(a: Image, b: Image) -> float:
	var total := 0.0
	var samples := 0
	for y in range(0, a.get_height(), 7):
		for x in range(0, a.get_width(), 7):
			var ca := a.get_pixel(x, y)
			var cb := b.get_pixel(x, y)
			total += absf(ca.r - cb.r) + absf(ca.g - cb.g) + absf(ca.b - cb.b) + absf(ca.a - cb.a)
			samples += 1
	return total / float(maxi(1, samples)) * 255.0 / 4.0


func _verify_geometry_and_cord() -> void:
	var feet := Vector2(640.0, 117.0)
	var rect: Rect2 = DaljiHighframe.cell_target_rect(feet)
	var scale := DaljiHighframe.CELL_DRAW_SIZE / DaljiHighframe.SOURCE_CELL_SIZE
	_expect((rect.position + DaljiHighframe.SOURCE_GROUND_ANCHOR * scale).distance_to(feet) < 0.01, "every pose should put the anchor feet on the same point")
	_expect(rect.size == Vector2(DaljiHighframe.CELL_DRAW_SIZE, DaljiHighframe.CELL_DRAW_SIZE), "every pose should draw at one scale")
	# Feet 70 px under the legacy visual centre: at 1920x1080 the centred idle head top
	# (screen y 117.6) then clears the top mini scoreboard (bottom edge y 115).
	var visual_center := Vector2(667.0, 70.0)
	_expect(DaljiHighframe.feet_from_visual_center(visual_center) == Vector2(667.0, 140.0), "the feet should hang 70 px under the legacy visual centre (scoreboard clearance)")
	var body: Rect2 = DaljiHighframe.body_rect(feet)
	_expect(is_equal_approx(body.get_center().x, feet.x) and body.size == DaljiHighframe.BODY_RECT_SIZE, "the shadow and status body rect should stay centred on the feet")
	_expect(body.end.y > feet.y and body.position.y < feet.y - 90.0, "the body rect should span the drawn body from head to feet")
	var star: Vector2 = DaljiHighframe.stun_star_center(feet)
	_expect(rect.has_point(star) and star.y < feet.y - 80.0, "stun stars should orbit the drawn head, not the paddle")
	var cord: Object = Stage1DaljiSpinningTopRenderer.new()
	var paengi_count: int = DaljiHighframe.MOTION_GRIDS["paengi"].z
	_expect(DaljiHighframe.PAENGI_STICK_TIP_POINTS.size() == paengi_count, "every paengi cell should declare its switch tip")
	for timer in [35.0, 27.0, 18.0, 9.0, 1.0]:
		var context := _dalji_context()
		context["boss_paengi_top_whip_active"] = true
		context["stage1_spinning_top_whip_timer"] = timer
		context["boss_paengi_top_whip_frame"] = int((1.0 - timer / 36.0) * 32.0)
		var cord_center: Vector2 = cord._get_boss_visual_rect(context, Vector2.ZERO).get_center()
		var tip: Vector2 = DaljiHighframe.paengi_stick_tip(context, cord_center)
		_expect(cord._get_whip_start(context, Vector2.ZERO).distance_to(tip) < 0.01, "the cord should leave the drawn switch tip (timer %.0f)" % timer)
		_expect(DaljiHighframe.cell_target_rect(DaljiHighframe.feet_from_visual_center(cord_center)).has_point(tip), "the switch tip should lie inside the drawn paengi cell")
		var drawn := _renderer()
		var selection: Dictionary = drawn._select_pose(context)
		var cell_tip: Vector2 = DaljiHighframe.PAENGI_STICK_TIP_POINTS[int(selection.get("frame", 0))]
		var expected_tip := DaljiHighframe.feet_from_visual_center(cord_center) + (cell_tip - DaljiHighframe.SOURCE_GROUND_ANCHOR) * scale
		_expect(tip.distance_to(expected_tip) < 0.01, "the cord tip should follow the drawn paengi cell (timer %.0f)" % timer)


# The paengi art always winds up and swings to Dalji's left, so the first whip (the left top)
# is the one the drawn switch reaches: its cord has to leave the drawn stick end and stay off
# her face on every tick it is drawn (the cord detaches when the top launches, 27 of the 36
# ticks left). The QA review shots (whip timers 30, 22 and 12 on the first top) keep the cord
# drawn past the strike, so those stay clear too. The second whip's windup still crosses her
# head: the art swings to the left only.
func _verify_paengi_cord_clears_face() -> void:
	var state: Object = DaljiSpinningTopState.new()
	_expect(bool(state.activate(_dalji_context(), {})), "precondition: the spinning-top cast should activate")
	var tops: Array = state.get("tops")
	_expect(tops.size() == 2, "precondition: a normal cast should park two tops")
	if tops.size() != 2:
		return
	var first: Dictionary = tops[0]
	var first_top := Vector2(float(first.get("x", 0.0)), float(first.get("y", 0.0)))
	var cord: Object = Stage1DaljiSpinningTopRenderer.new()
	var drawn := _renderer()
	var scale := DaljiHighframe.CELL_DRAW_SIZE / DaljiHighframe.SOURCE_CELL_SIZE
	var segments: int = Stage1DaljiSpinningTopRenderer.WHIP_SEGMENTS
	var launch: float = DaljiSpinningTopState.PER_HIT_WHIP_FRAMES * (1.0 - DaljiSpinningTopState.STRIKE_FRAME_RATIO)
	var timers: Array[float] = [30.0, 22.0, 12.0]
	var whip_timer: float = DaljiSpinningTopState.PER_HIT_WHIP_FRAMES
	while whip_timer > launch:
		timers.append(whip_timer)
		whip_timer -= 0.25
	_expect(timers.size() > 30, "the cord check should cover every drawn tick of the first whip")
	var first_face := PackedVector2Array()
	for timer in timers:
		var context := _dalji_context()
		context["boss_paengi_top_whip_active"] = true
		context["stage1_spinning_top_whip_timer"] = timer
		var cell := int(drawn._select_pose(context).get("frame", -1))
		var start: Vector2 = cord._get_whip_start(context, Vector2.ZERO)
		# _draw_whip_line: quadratic start -> control -> top, the control bowed 20 px up and
		# swaying with the whip timer, drawn as WHIP_SEGMENTS straight 3 px segments.
		var control := Vector2((start.x + first_top.x) * 0.5 + sin(timer * 0.5) * 30.0, (start.y + first_top.y) * 0.5 - 20.0)
		var cord_points := PackedVector2Array()
		for i in range(segments + 1):
			var point: Vector2 = cord._quadratic_point(start, control, first_top, float(i) / float(segments))
			cord_points.append(point)
		var feet := DaljiHighframe.feet_from_visual_center(cord._get_boss_visual_rect(context, Vector2.ZERO).get_center())
		var face := PackedVector2Array()
		for outline_point: Vector2 in _paengi_face(cell):
			face.append(feet + (outline_point - DaljiHighframe.SOURCE_GROUND_ANCHOR) * scale)
		if first_face.is_empty():
			first_face = face
		_expect(_polyline_clearance(cord_points, face) > 1.5, "the first whip's cord should stay off Dalji's face (timer %.2f, cell %d)" % [timer, cell])
	# The check has to see a cord that does cross: the whip tip through the face centre.
	var probe_context := _dalji_context()
	probe_context["boss_paengi_top_whip_active"] = true
	probe_context["stage1_spinning_top_whip_timer"] = 30.0
	var probe_start: Vector2 = cord._get_whip_start(probe_context, Vector2.ZERO)
	var probe_feet := DaljiHighframe.feet_from_visual_center(cord._get_boss_visual_rect(probe_context, Vector2.ZERO).get_center())
	var probe_face := PackedVector2Array()
	for outline_point: Vector2 in PAENGI_FACE_SWING:
		probe_face.append(probe_feet + (outline_point - DaljiHighframe.SOURCE_GROUND_ANCHOR) * scale)
	var through := PackedVector2Array([probe_start, probe_feet + (Vector2(175.0, 135.0) - DaljiHighframe.SOURCE_GROUND_ANCHOR) * scale, first_top])
	_expect(_polyline_clearance(through, probe_face) <= 0.0, "precondition: the face check should catch a cord through the face")
	_expect(not first_face.is_empty(), "precondition: the face outline should be placed on the drawn cell")


func _paengi_face(cell: int) -> Array:
	if cell < 5:
		return PAENGI_FACE_WINDUP
	if cell < 8:
		return PAENGI_FACE_SWING
	return PAENGI_FACE_HELD


# 0 when the polyline enters the polygon, else the smallest segment-to-edge distance.
func _polyline_clearance(points: PackedVector2Array, polygon: PackedVector2Array) -> float:
	if not Geometry2D.intersect_polyline_with_polygon(points, polygon).is_empty():
		return 0.0
	var best := INF
	for i in range(points.size() - 1):
		for j in range(polygon.size()):
			var closest := Geometry2D.get_closest_points_between_segments(points[i], points[i + 1], polygon[j], polygon[(j + 1) % polygon.size()])
			best = minf(best, closest[0].distance_to(closest[1]))
	return best


func _verify_variant_isolation() -> void:
	var actor: Object = Stage1BossActorRenderer.new()
	actor.prewarm_assets()
	var dalji: Object = actor.get("dalji_highframe_renderer")
	var before := float(dalji.get("time_sec"))
	var static_texture := ImageTexture.create_from_image(Image.create(768, 768, false, Image.FORMAT_RGBA8))
	for variant in ["gaksital", "pododaejang"]:
		var context := _dalji_context()
		context["stage1_boss_variant"] = variant
		context["boss_idle_sheet"] = static_texture
		var selection: Dictionary = actor._select_sheet(context)
		if variant == "gaksital":
			# 2026-10-07: the mask dancer draws from his own high-frame renderer, never Dalji's.
			_expect(selection.get("texture") != static_texture and str(selection.get("anchor", "gaksital")) == "gaksital", "gaksital should draw from its own high-frame renderer")
			continue
		_expect(selection.get("texture") == static_texture, "%s should keep its own sheet selection" % variant)
		_expect(not selection.has("source_rect"), "%s should keep the legacy grid path" % variant)
	_expect(is_equal_approx(float(dalji.get("time_sec")), before), "variant draws should not advance the Dalji clocks")
	var dalji_selection: Dictionary = actor._select_sheet(_dalji_context())
	_expect(dalji_selection.has("source_rect") and str(dalji_selection.get("key", "")) == "idle", "Dalji should draw from the high-frame renderer")
	var unset := _dalji_context()
	unset.erase("stage1_boss_variant")
	_expect(actor._select_sheet(unset).has("source_rect"), "an unset Stage 1 variant should draw Dalji")


func _verify_no_load_in_draw() -> void:
	var path := str(DaljiHighframe.POSE_PATHS["idle"])
	ProjectResourceLoader.evict_cached_texture(path)
	var cold: Object = DaljiHighframe.new()
	var selection: Dictionary = cold.select({}, 300.0)
	_expect(selection.is_empty(), "a sheet that is not resident should not be drawn")
	_expect(ProjectResourceLoader.get_cached_texture(path) == null, "draw should never load a sheet")
	ProjectResourceLoader.load_imported_texture(path)
	_expect(not cold.select({}, 300.0).is_empty(), "a resident sheet should be picked up without a reload")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
