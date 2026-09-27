extends SceneTree

# expect-zero-object-leaks

# Stage 3 Hwanmyo Yeonmyo high-frame sheets (2026-09-27): declared grids, the
# one-camera draw contract, clocks and progress segments, stun and result
# priority, the resource paths that feed the shared ball-contact clock and the
# defeat-continue portal, and every sheet loading from a clean checkout.

const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const SpriteContextBuilder := preload("res://scripts/core/battle_update_effects_sprite_context_builder.gd")
const DefeatChanceGemsContinueScreen := preload("res://scripts/core/defeat_chance_gems_continue_screen.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const Stage3CurseChestState := preload("res://scripts/stages/stage3/stage3_curse_chest_state.gd")
const Stage3TearShowerState := preload("res://scripts/stages/stage3/stage3_tear_shower_state.gd")
const Stage3MenheraBossActorRenderer := preload("res://scripts/stages/stage3/stage3_menhera_boss_actor_renderer.gd")

const STEP := 1.0 / 60.0
const HIGHFRAME_DIR := "res://assets/sprites/stage3/yeonmyo/"
const EXPECTED_GRIDS := {
	"walk_right": Vector3i(4, 6, 23),
	"walk_left": Vector3i(4, 6, 24),
	"idle": Vector3i(3, 5, 14),
	"tearfall_cast": Vector3i(6, 7, 41),
	"curse_chest_throw": Vector3i(5, 7, 33),
	"attack": Vector3i(4, 7, 27),
	"dash_right": Vector3i(5, 5, 25),
	"dash_left": Vector3i(4, 7, 27),
	"turn": Vector3i(4, 5, 20),
	"stun": Vector3i(6, 8, 47),
	"victory": Vector3i(6, 8, 48),
	"defeat": Vector3i(4, 6, 21),
	"defeat_slump": Vector3i(4, 4, 16),
}

var _failures: Array[String] = []


class DrawProbe:
	extends Node2D

	var renderer: Object = null
	var contexts: Array = []
	var completed := 0

	func _draw() -> void:
		for context_value in contexts:
			renderer.draw(self, context_value, Vector2.ZERO)
			completed += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_declared_grids()
	_verify_feet_line()
	_verify_scoreboard_clearance()
	_verify_clean_checkout_paths()
	_verify_shared_resource_paths()
	_verify_ball_contact_clock_class()
	_verify_continue_portal()
	_verify_priority()
	_verify_walk_idle_turn()
	_verify_stun()
	_verify_ball_contact_segments()
	_verify_curse_chest_throw()
	_verify_tearfall_cast()
	_verify_dash()
	_verify_results()
	await _verify_transition_prewarm()
	await _verify_real_draw()
	if _failures.is_empty():
		print("stage3_yeonmyo_highframe_sprite_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_declared_grids() -> void:
	var grids: Dictionary = Stage3MenheraBossActorRenderer.MOTION_GRIDS
	_expect(grids.size() == EXPECTED_GRIDS.size(), "renderer should declare exactly the %d high-frame motions" % EXPECTED_GRIDS.size())
	_expect(Stage3MenheraBossActorRenderer.PREWARM_TEXTURE_KEYS.size() == EXPECTED_GRIDS.size(), "staged prewarm should load one sheet per declared motion")
	var renderer: Object = Stage3MenheraBossActorRenderer.new()
	renderer.prewarm_assets()
	for key in EXPECTED_GRIDS:
		var grid: Vector3i = grids.get(key, Vector3i.ZERO)
		_expect(grid == EXPECTED_GRIDS[key], "%s should declare grid %s, got %s" % [key, EXPECTED_GRIDS[key], grid])
		var texture: Texture2D = renderer._get_texture(str(key))
		_expect(texture != null, "%s high-frame sheet should load" % key)
		if texture == null:
			continue
		_expect(not (texture is ImageTexture), "%s should hold the imported VRAM-compressed sheet, not a raw PNG ImageTexture (%s)" % [key, texture.get_class()])
		_expect(texture.get_size() == Vector2(grid.x, grid.y) * 320.0, "%s atlas should be its declared %dx%d grid of 320px cells, got %s" % [key, grid.x, grid.y, texture.get_size()])
		_expect(grid.z > 8 and grid.z <= grid.x * grid.y and grid.z > (grid.y - 1) * grid.x, "%s should fill its last row and keep more than the old 8 cells, got %s" % [key, grid])
		var first_rect: Rect2 = renderer._get_cell_rect(texture, str(key), 0)
		var last_rect: Rect2 = renderer._get_cell_rect(texture, str(key), grid.z - 1)
		_expect(first_rect.size == Vector2(320.0, 320.0), "%s should slice one whole 320px camera cell" % key)
		_expect(last_rect.end.x <= texture.get_size().x and last_rect.end.y <= texture.get_size().y, "%s last cell should stay inside the atlas" % key)
		_expect(renderer._get_cell_rect(texture, str(key), grid.z + 5) == last_rect, "%s should clamp past its declared frame count" % key)
	var status: Dictionary = renderer.get_asset_status()
	for flag in ["walk", "idle", "tearfall_cast", "curse_chest_throw", "attack", "dash", "turn", "stun", "victory", "defeat"]:
		_expect(bool(status.get(flag, false)), "asset status should report %s" % flag)
	_expect(int(status.get("walk_frame_count", 0)) == 23, "walk should slice into its 23 declared cells")
	_expect(int(status.get("curse_chest_throw_frame_count", 0)) == 33, "curse chest throw should slice into its 33 declared cells")
	_expect(int(status.get("tearfall_cast_frame_count", 0)) == 41, "tear cast should slice into its 41 declared cells")
	var steps := 0
	var staged: Object = Stage3MenheraBossActorRenderer.new()
	while steps < 32:
		steps += 1
		if bool(staged.prewarm_assets_step()):
			break
	_expect(steps == EXPECTED_GRIDS.size(), "staged prewarm should take one step per sheet, took %d" % steps)
	var geometry: Dictionary = renderer.get_debug_frame_geometry()
	_expect(geometry.get("cell_draw_size", Vector2.ZERO) == Vector2(137.0, 137.0), "every motion should draw one 137px camera cell")
	_expect(geometry.get("source_ground_anchor", Vector2.ZERO) == Vector2(160.0, 262.5), "every motion should share the front-step feet anchor")


# The packing tool puts every take's feet on the front-step anchor line: the
# lowest used row of a 320px cell sits 2-6px under the 262.5px anchor (soft edge
# and contact shadow). Takes framed off the anchor camera (dizzy stun high,
# chest throw low then high, tear cast high) must have been moved onto it.
func _verify_feet_line() -> void:
	var renderer: Object = Stage3MenheraBossActorRenderer.new()
	var every_cell := ["stun", "curse_chest_throw"]
	for key in ["walk_right", "walk_left", "idle", "tearfall_cast", "curse_chest_throw", "attack", "dash_right", "dash_left", "turn", "stun", "victory", "defeat"]:
		var path := str(renderer._get_texture_path(str(key)))
		var image := Image.load_from_file(ProjectSettings.globalize_path(path))
		_expect(image != null and not image.is_empty(), "%s source PNG should load for the feet-line audit" % key)
		if image == null or image.is_empty():
			continue
		var grid: Vector3i = Stage3MenheraBossActorRenderer.MOTION_GRIDS.get(key, Vector3i(1, 1, 1))
		var cells: Array = range(grid.z) if every_cell.has(key) else [0]
		var lowest := 999
		var highest := -1
		for cell in cells:
			@warning_ignore("integer_division")
			var origin := Vector2i((int(cell) % grid.x) * 320, (int(cell) / grid.x) * 320)
			var used: Rect2i = image.get_region(Rect2i(origin, Vector2i(320, 320))).get_used_rect()
			lowest = mini(lowest, used.end.y)
			highest = maxi(highest, used.end.y)
		_expect(lowest >= 263 and highest <= 269, "%s feet should sit on the anchor line (used-rect bottom 263-269), got %d-%d" % [key, lowest, highest])


# The top scoreboard covers the centre lane down to boss_pos.y + 13 (1920x1080
# full bleed). Every body pose must stay below it at every cell; only the tips
# of the victory and tear-cast talisman rings may pass under it.
func _verify_scoreboard_clearance() -> void:
	var renderer: Object = Stage3MenheraBossActorRenderer.new()
	var scale := Stage3MenheraBossActorRenderer.CELL_DRAW_SIZE / Stage3MenheraBossActorRenderer.SOURCE_CELL_SIZE
	var feet_below_boss_pos := 20.0 + Stage3MenheraBossActorRenderer.VISUAL_CENTER_Y_OFFSET + Stage3MenheraBossActorRenderer.FOOT_BELOW_CENTER
	for key in ["walk_right", "walk_left", "idle", "curse_chest_throw", "attack", "dash_right", "dash_left", "turn", "stun", "defeat", "defeat_slump"]:
		var image := Image.load_from_file(ProjectSettings.globalize_path(str(renderer._get_texture_path(str(key)))))
		if image == null or image.is_empty():
			_expect(false, "%s source PNG should load for the scoreboard audit" % key)
			continue
		var grid: Vector3i = Stage3MenheraBossActorRenderer.MOTION_GRIDS.get(key, Vector3i(1, 1, 1))
		var highest := 1.0e9
		for cell in range(grid.z):
			@warning_ignore("integer_division")
			var origin := Vector2i((cell % grid.x) * 320, (cell / grid.x) * 320)
			var used: Rect2i = image.get_region(Rect2i(origin, Vector2i(320, 320))).get_used_rect()
			var top := feet_below_boss_pos - (Stage3MenheraBossActorRenderer.SOURCE_GROUND_ANCHOR.y - float(used.position.y)) * scale
			highest = minf(highest, top)
		_expect(highest >= 13.0, "%s should stay below the top scoreboard (boss_pos.y + 13), highest cell reaches +%.1f" % [key, highest])
	# Psycho-ball afterimages are recorded at boss_pos + (w/2, h/2 + 31); they
	# must land on the live body's feet after the placement shift.
	var boss_pos := Vector2(330.0, 25.0)
	var recorded_center := boss_pos + Vector2(50.0, 20.0 + 31.0)
	var live_feet := boss_pos + Vector2(50.0, feet_below_boss_pos)
	_expect(renderer._overdrive_trail_feet(recorded_center) == live_feet, "overdrive afterimages should stand on the live body's feet")


func _verify_clean_checkout_paths() -> void:
	var renderer: Object = Stage3MenheraBossActorRenderer.new()
	var paths: Array = []
	for key in Stage3MenheraBossActorRenderer.PREWARM_TEXTURE_KEYS:
		paths.append(renderer._get_texture_path(str(key)))
	for path in [
		BattleBossSpritePaths.STAGE3_MENHERA_BOSS_WALK_PATH,
		BattleBossSpritePaths.STAGE3_MENHERA_BOSS_ATTACK_PATH,
		BattleBossSpritePaths.STAGE3_MENHERA_BOSS_DASH_PATH,
		BattleBossSpritePaths.STAGE3_MENHERA_BOSS_VICTORY_PATH,
		BattleBossSpritePaths.STAGE3_MENHERA_BOSS_DEFEAT_PATH,
	]:
		paths.append(path)
	for path_value in paths:
		var path := str(path_value)
		_expect(path.begins_with(HIGHFRAME_DIR) and path.contains("_highframe_v1_"), "Stage 3 boss sheet %s should be a high-frame v1 sheet" % path)
		_expect(not path.contains("_8f_"), "Stage 3 boss sheet %s must not point at the uncommitted 8-cell sheets" % path)
		_expect(FileAccess.file_exists(path), "Stage 3 boss sheet should exist: %s" % path)
		_expect(FileAccess.file_exists(path + ".import"), "Stage 3 boss sheet should ship its import settings: %s" % path)
		_expect(ProjectResourceLoader.load_texture(path) != null, "Stage 3 boss sheet should load: %s" % path)


func _verify_shared_resource_paths() -> void:
	var renderer: Object = Stage3MenheraBossActorRenderer.new()
	_expect(BattleBossSpritePaths.STAGE3_MENHERA_BOSS_WALK_PATH == renderer._get_texture_path("walk_right"), "shared walk key should carry the renderer's right walk sheet")
	_expect(BattleBossSpritePaths.STAGE3_MENHERA_BOSS_ATTACK_PATH == renderer._get_texture_path("attack"), "shared attack key should carry the renderer's ball-contact sheet")
	_expect(BattleBossSpritePaths.STAGE3_MENHERA_BOSS_DASH_PATH == renderer._get_texture_path("dash_right"), "shared dash key should carry the renderer's right dash sheet")
	_expect(BattleBossSpritePaths.STAGE3_MENHERA_BOSS_DEFEAT_PATH == renderer._get_texture_path("defeat"), "shared defeat key should carry the renderer's point-loss sheet")
	var resources: Object = BattleResources.new()
	var expected := {
		"boss_sprite_sheet": BattleBossSpritePaths.STAGE3_MENHERA_BOSS_WALK_PATH,
		"boss_attack_sheet": BattleBossSpritePaths.STAGE3_MENHERA_BOSS_ATTACK_PATH,
		"boss_hit_sprite_sheet": BattleBossSpritePaths.STAGE3_MENHERA_BOSS_ATTACK_PATH,
		"boss_dash_sheet": BattleBossSpritePaths.STAGE3_MENHERA_BOSS_DASH_PATH,
		"boss_victory_sheet": BattleBossSpritePaths.STAGE3_MENHERA_BOSS_VICTORY_PATH,
		"boss_defeat_sheet": BattleBossSpritePaths.STAGE3_MENHERA_BOSS_DEFEAT_PATH,
	}
	var found := {}
	for spec_value in resources._get_stage3_boss_texture_specs(true):
		if not (spec_value is Dictionary):
			continue
		for key in (spec_value as Dictionary).get("keys", []):
			found[str(key)] = str((spec_value as Dictionary).get("path", ""))
	for key in expected:
		_expect(str(found.get(key, "")) == str(expected[key]), "Stage 3 battle resource %s should load %s, got %s" % [key, expected[key], found.get(key, "")])
	# The loader cache is shared with the boss renderer and the first reader wins, so
	# every Stage 3 boss spec must ask for the imported sheet.
	for spec_value in resources._get_stage3_boss_texture_specs(true):
		if spec_value is Dictionary:
			_expect(bool((spec_value as Dictionary).get("prefer_imported", false)), "Stage 3 battle resource %s should read the imported VRAM-compressed sheet" % str((spec_value as Dictionary).get("keys", [])))


func _verify_ball_contact_clock_class() -> void:
	var texture: Texture2D = ProjectResourceLoader.load_texture(BattleBossSpritePaths.STAGE3_MENHERA_BOSS_ATTACK_PATH)
	_expect(texture != null, "Stage 3 ball-contact sheet should load for the shared clock check")
	if texture == null:
		return
	_expect(texture.get_size().x != texture.get_size().y, "Stage 3 ball-contact sheet must stay non-square, got %s" % texture.get_size())
	var builder: Object = SpriteContextBuilder.new()
	var context: Dictionary = builder.build_context({"boss_attack_sheet": texture, "boss_sprite_sheet": texture}, "smasher")
	_expect(bool(context.get("boss_has_hit_sprite", false)), "Stage 3 ball-contact sheet should keep the shared hit animation on")
	_expect(int(context.get("boss_hit_frame_count", 0)) == 8, "Stage 3 ball contact should keep the shared 8-step clock, got %s" % context.get("boss_hit_frame_count"))
	_expect(is_equal_approx(float(context.get("boss_hit_frame_speed", 0.0)), 0.075), "Stage 3 ball contact should keep 0.075 s steps")
	# Reverse leg: a square sheet of the same class would switch the shared clock.
	var square := ImageTexture.create_from_image(Image.create(1600, 1600, false, Image.FORMAT_RGBA8))
	var square_context: Dictionary = builder.build_context({"boss_attack_sheet": square}, "smasher")
	_expect(int(square_context.get("boss_hit_frame_count", 0)) == 16, "a square attack sheet should flip the shared clock to 16 steps (the trap this sheet avoids)")


func _verify_continue_portal() -> void:
	var texture: Texture2D = ProjectResourceLoader.load_texture(BattleBossSpritePaths.STAGE3_MENHERA_BOSS_VICTORY_PATH)
	_expect(texture != null, "Stage 3 continue portal should load")
	if texture == null:
		return
	_expect(texture.get_size() == Vector2(1536.0, 768.0), "Stage 3 continue portal should be a 4x2 grid of 384px cells, got %s" % texture.get_size())
	var screen: Object = DefeatChanceGemsContinueScreen.new()
	_expect(screen._get_boss_victory_source_rect(texture, 3, 7) == Rect2(1152.0, 384.0, 384.0, 384.0), "Stage 3 continue slicer should read the portal as 4x2 cells")
	_expect(screen._get_boss_victory_source_rect(texture, 3, 8) == Rect2(0.0, 0.0, 384.0, 384.0), "Stage 3 continue portal should loop its eight cells")
	var specs_value: Variant = BattleResources.new()._get_result_texture_specs("smasher", 3, {"player_defeat_active": true, "boss_victory_active": true})
	var victory_paths: Array = []
	for spec_value in specs_value if specs_value is Array else []:
		if spec_value is Dictionary and ((spec_value as Dictionary).get("keys", []) as Array).has("boss_victory_sheet"):
			victory_paths.append(str((spec_value as Dictionary).get("path", "")))
			_expect(bool((spec_value as Dictionary).get("prefer_imported", false)), "Stage 3 continue portal spec should read the imported VRAM-compressed sheet")
	_expect(victory_paths == [BattleBossSpritePaths.STAGE3_MENHERA_BOSS_VICTORY_PATH], "Stage 3 result prewarm should load the continue portal, got %s" % [victory_paths])


func _verify_priority() -> void:
	var boss: Object = Stage3MenheraBossActorRenderer.new()
	boss.prewarm_assets()
	var everything := {
		"boss_defeat_active": true,
		"boss_victory_active": true,
		"active_item_boss_stun_active": true,
		"boss_dash_active": true,
		"stage3_curse_chest_throw_anim_active": true,
		"stage3_tear_shower_cast_active": true,
		"boss_hit_active": true,
		"boss_result_elapsed": 0.2,
	}
	var order := ["defeat", "victory", "stun", "dash_right", "curse_chest_throw", "tearfall_cast", "attack"]
	var flags := ["boss_defeat_active", "boss_victory_active", "active_item_boss_stun_active", "boss_dash_active", "stage3_curse_chest_throw_anim_active", "stage3_tear_shower_cast_active", "boss_hit_active"]
	var context := everything.duplicate()
	for index in range(order.size()):
		var key := str(boss._select_pose(context).get("key", ""))
		_expect(key == str(order[index]), "priority step %d should select %s, got %s" % [index, order[index], key])
		context.erase(flags[index])
	_expect(str(boss._select_pose({}).get("key", "")) == "idle", "a stationary boss should breathe in the idle loop instead of freezing on walk cell 0")
	for stun_key in ["status_boss_stun_active", "ragnarok_hammer_boss_stun_active", "boss_electric_stun_active"]:
		_expect(str(boss._select_pose({stun_key: true, "boss_hit_active": true}).get("key", "")) == "stun", "%s should select the dizzy stun loop" % stun_key)


func _verify_walk_idle_turn() -> void:
	var walker: Object = Stage3MenheraBossActorRenderer.new()
	walker.prewarm_assets()
	walker._update_motion_state(STEP, 300.0, {})
	for index in range(12):
		walker._update_motion_state(STEP, 304.0 + float(index) * 4.0, {})
	var stride: Dictionary = walker._select_pose({})
	_expect(str(stride.get("key", "")) == "walk_right" and int(stride.get("frame", -1)) == 11, "walk should run 23 cells per 0.40 s stride on its own clock, got %s" % stride)
	for index in range(8):
		walker._update_motion_state(STEP, 348.0 - float(index + 1) * 4.0, {})
	_expect(str(walker._select_pose({}).get("key", "")) == "turn", "a reversal held past 0.08 s should play the turn")
	for _index in range(24):
		walker._update_motion_state(STEP, 300.0, {"boss_is_walking": true, "boss_facing": -1})
	_expect(str(walker._select_pose({}).get("key", "")) == "walk_left", "after the 0.385 s turn she should walk left on the left sheet")

	var flicker: Object = Stage3MenheraBossActorRenderer.new()
	flicker.prewarm_assets()
	flicker._update_motion_state(STEP, 300.0, {})
	flicker._update_motion_state(STEP, 304.0, {})
	for index in range(3):
		flicker._update_motion_state(STEP, 300.0 - float(index) * 4.0, {})
	_expect(str(flicker._select_pose({}).get("key", "")) == "walk_right", "a reversal shorter than the hold should not turn")

	var turner: Object = Stage3MenheraBossActorRenderer.new()
	turner.prewarm_assets()
	turner._update_motion_state(STEP, 300.0, {})
	turner._update_motion_state(STEP, 304.0, {})
	for index in range(5):
		turner._update_motion_state(STEP, 300.0 - float(index) * 4.0, {})
	var turn_start: Dictionary = turner._select_pose({})
	_expect(str(turn_start.get("key", "")) == "turn" and int(turn_start.get("frame", -1)) == 0, "the turn should open on its first cell, got %s" % turn_start)
	for _index in range(12):
		turner._update_motion_state(STEP, 280.0, {"boss_is_walking": true})
	var mid_turn: Dictionary = turner._select_pose({})
	_expect(str(mid_turn.get("key", "")) == "turn" and int(mid_turn.get("frame", -1)) == 11, "the turn should cross its 20 cells in 0.385 s, got %s" % mid_turn)
	_expect(turner._get_turn_hop_offset() < -1.5, "the turn should keep its small hop")

	# A reversal hidden by a dash re-faces silently; a dash that cuts a turn short
	# leaves her facing the new way without a late turn afterwards.
	var dasher: Object = Stage3MenheraBossActorRenderer.new()
	dasher.prewarm_assets()
	dasher._update_motion_state(STEP, 300.0, {})
	dasher._update_motion_state(STEP, 304.0, {})
	for index in range(5):
		dasher._update_motion_state(STEP, 296.0 - float(index) * 8.0, {"boss_dash_active": true})
	dasher._update_motion_state(STEP, 256.0, {})
	_expect(str(dasher._select_pose({}).get("key", "")) == "walk_left", "a reversal hidden by a dash should re-face without a late turn")
	var interrupted: Object = Stage3MenheraBossActorRenderer.new()
	interrupted.prewarm_assets()
	interrupted._update_motion_state(STEP, 300.0, {})
	interrupted._update_motion_state(STEP, 304.0, {})
	for index in range(5):
		interrupted._update_motion_state(STEP, 300.0 - float(index) * 4.0, {})
	_expect(str(interrupted._select_pose({}).get("key", "")) == "turn", "the interrupted leg should start from a real turn")
	for index in range(2):
		interrupted._update_motion_state(STEP, 276.0 - float(index) * 8.0, {"boss_dash_active": true})
	interrupted._update_motion_state(STEP, 256.0, {})
	_expect(str(interrupted._select_pose({}).get("key", "")) == "walk_left", "a dash should end a turn facing the new way instead of resuming it")

	var breather: Object = Stage3MenheraBossActorRenderer.new()
	breather.prewarm_assets()
	for _index in range(30):
		breather._update_motion_state(STEP, 300.0, {})
	var breath: Dictionary = breather._select_pose({})
	_expect(str(breath.get("key", "")) == "idle" and int(breath.get("frame", -1)) == 6, "idle should breathe 14 cells per 26/24 s, got %s" % breath)
	for index in range(2):
		breather._update_motion_state(STEP, 304.0 + float(index) * 4.0, {})
	var restarted: Dictionary = breather._select_pose({})
	_expect(str(restarted.get("key", "")) == "walk_right" and int(restarted.get("frame", -1)) <= 1, "a new walk should restart the stride from its first cells, got %s" % restarted)


func _verify_stun() -> void:
	var boss: Object = Stage3MenheraBossActorRenderer.new()
	boss.prewarm_assets()
	var stun := {"active_item_boss_stun_active": true}
	for _tick in range(20):
		boss._update_motion_state(STEP * 2.0, 300.0, stun)
	var sway := int(boss._select_pose(stun).get("frame", -1))
	_expect(sway == 15, "the stun should sway 47 cells per 49/24 s, got cell %d" % sway)
	boss._update_motion_state(STEP, 300.0, {})
	boss._update_motion_state(STEP, 300.0, stun)
	_expect(int(boss._select_pose(stun).get("frame", -1)) == 0, "a new stun should restart the sway from its first cell")


func _verify_ball_contact_segments() -> void:
	var boss: Object = Stage3MenheraBossActorRenderer.new()
	boss.prewarm_assets()
	_expect(Stage3MenheraBossActorRenderer.ATTACK_APEX_CELL == 17 and Stage3MenheraBossActorRenderer.ATTACK_RECOVER_CELL == 18, "ball contact should keep one apex cell between the build and the recovery")
	var cases := [[0.0, 0], [0.25, 8], [0.49, 16], [0.5, 17], [0.6, 17], [0.625, 18], [0.999, 26]]
	for case_value in cases:
		var progress := float(case_value[0])
		var frame := int(boss._select_pose({"boss_hit_active": true, "boss_hit_progress": progress, "boss_hit_frame": 1}).get("frame", -1))
		_expect(frame == int(case_value[1]), "published hit progress %.3f should pick cell %d, got %d" % [progress, case_value[1], frame])
	var anticipated := {"boss_hit_active": true, "boss_hit_frame": 4}
	boss._update_motion_state(STEP, 300.0, anticipated)
	_expect(int(boss._select_pose(anticipated).get("frame", -1)) == 17, "an anticipated strike starting at step 4 should open on the apex")
	for _index in range(3):
		boss._update_motion_state(STEP, 300.0, anticipated)
	_expect(int(boss._select_pose(anticipated).get("frame", -1)) == 17, "the apex should hold for the whole contact step")
	var recover := {"boss_hit_active": true, "boss_hit_frame": 5}
	boss._update_motion_state(STEP, 300.0, recover)
	_expect(int(boss._select_pose(recover).get("frame", -1)) == 18, "step 5 should open the recovery")
	var build := {"boss_hit_active": true, "boss_hit_frame": 2}
	boss._update_motion_state(STEP, 300.0, build)
	_expect(int(boss._select_pose(build).get("frame", -1)) == 8, "step 2 should open on its build cell")
	for _index in range(3):
		boss._update_motion_state(STEP, 300.0, build)
	_expect(int(boss._select_pose(build).get("frame", -1)) == 11, "build cells should keep moving inside a 0.075 s step")


func _verify_curse_chest_throw() -> void:
	var boss: Object = Stage3MenheraBossActorRenderer.new()
	boss.prewarm_assets()
	var cases := [[0.0, 0], [0.25, 8], [0.499, 15], [0.5, 16], [0.8, 25], [5.0 / 6.0, 27], [0.999, 32]]
	for case_value in cases:
		var progress := float(case_value[0])
		var pose: Dictionary = boss._select_pose({"stage3_curse_chest_throw_anim_active": true, "stage3_curse_chest_throw_anim_progress": progress})
		_expect(str(pose.get("key", "")) == "curse_chest_throw" and int(pose.get("frame", -1)) == int(case_value[1]), "throw progress %.3f should pick cell %d, got %s" % [progress, case_value[1], pose])
	var rng := RandomNumberGenerator.new()
	rng.seed = 39101
	var owner: Object = Stage3CurseChestState.new(rng)
	owner.activate({})
	owner.update(0.3, _runtime_context(), {})
	var windup: Dictionary = owner.get_actor_draw_context(false)
	_expect(int(boss._select_pose(windup).get("frame", -1)) == Stage3MenheraBossActorRenderer.CURSE_CHEST_THROW_SWING_CELL, "the live 0.3 s wind-up should start the swing")
	owner.update(0.2, _runtime_context(), {})
	var release: Dictionary = owner.get_actor_draw_context(false)
	_expect(str(owner.get("curse_phase")) == "throwing", "the 0.5 s wind-up expiry should release the chest projectile")
	_expect(int(boss._select_pose(release).get("frame", -1)) == Stage3MenheraBossActorRenderer.CURSE_CHEST_THROW_RELEASE_CELL, "the projectile release should land on the first empty-paw cell")


func _verify_tearfall_cast() -> void:
	var boss: Object = Stage3MenheraBossActorRenderer.new()
	boss.prewarm_assets()
	for case_value in [[0.0, 0], [0.5, 20], [0.999, 40]]:
		var progress := float(case_value[0])
		var pose: Dictionary = boss._select_pose({"stage3_tear_shower_cast_active": true, "stage3_tear_shower_cast_progress": progress})
		_expect(str(pose.get("key", "")) == "tearfall_cast" and int(pose.get("frame", -1)) == int(case_value[1]), "cast progress %.3f should pick cell %d, got %s" % [progress, case_value[1], pose])
	var rng := RandomNumberGenerator.new()
	rng.seed = 38101
	var owner: Object = Stage3TearShowerState.new(rng)
	owner.activate({}, {})
	owner.update(Stage3TearShowerState.CAST_DURATION_SEC * 0.5, _runtime_context(), {})
	var live: Dictionary = owner.get_actor_draw_context(false)
	_expect(int(boss._select_pose(live).get("frame", -1)) == 20, "the live 0.4 s cast should sit on the middle cast cell")


func _verify_dash() -> void:
	var boss: Object = Stage3MenheraBossActorRenderer.new()
	boss.prewarm_assets()
	var right: Dictionary = boss._select_pose({"boss_dash_active": true, "boss_dash_direction": 1, "boss_dash_progress": 0.5, "boss_dash_frame": 2})
	_expect(str(right.get("key", "")) == "dash_right" and int(right.get("frame", -1)) == 12, "dash progress should walk through all 25 right-dash cells, got %s" % right)
	var left: Dictionary = boss._select_pose({"boss_dash_active": true, "boss_dash_direction": -1, "boss_dash_progress": 0.999})
	_expect(str(left.get("key", "")) == "dash_left" and int(left.get("frame", -1)) == 26, "the left dash should use its own sheet to the settle cell, got %s" % left)


func _verify_results() -> void:
	var boss: Object = Stage3MenheraBossActorRenderer.new()
	boss.prewarm_assets()
	var burst: Dictionary = boss._select_pose({"boss_victory_active": true, "boss_result_elapsed": 0.5})
	_expect(str(burst.get("key", "")) == "victory" and int(burst.get("frame", -1)) == 16, "a won point should play the 48-cell ring burst at the accepted pace, got %s" % burst)
	var held: Dictionary = boss._select_pose({"boss_victory_active": true, "boss_result_elapsed": ScoreboardState.SCOREBOARD_TOTAL_DURATION})
	_expect(int(held.get("frame", -1)) == 47, "the ring burst should finish inside the 1.75 s scoreboard")
	_expect(Stage3MenheraBossActorRenderer.MATCH_DEFEAT_SLUMP_DELAY_SEC > ScoreboardState.SCOREBOARD_TOTAL_DURATION, "a lost point's scoreboard must end before the sit-down can start")
	var point_loss: Dictionary = boss._select_pose({"boss_defeat_active": true, "boss_result_elapsed": ScoreboardState.SCOREBOARD_TOTAL_DURATION})
	_expect(str(point_loss.get("key", "")) == "defeat" and int(point_loss.get("frame", -1)) == 20, "a lost point should end standing among the fallen talismans, got %s" % point_loss)
	var slump_start := Stage3MenheraBossActorRenderer.MATCH_DEFEAT_SLUMP_DELAY_SEC
	var slump: Dictionary = boss._select_pose({"boss_defeat_active": true, "boss_result_elapsed": slump_start + 0.30})
	_expect(str(slump.get("key", "")) == "defeat_slump" and int(slump.get("frame", -1)) == 8, "the match-end loot phase should sit her down, got %s" % slump)
	var seated: Dictionary = boss._select_pose({"boss_defeat_active": true, "boss_result_elapsed": slump_start + 3.0})
	_expect(str(seated.get("key", "")) == "defeat_slump" and int(seated.get("frame", -1)) == 15, "she should stay seated on the last slump cell, got %s" % seated)
	var clocked: Object = Stage3MenheraBossActorRenderer.new()
	clocked.prewarm_assets()
	var point_won := {"boss_victory_active": true}
	for _tick in range(30):
		clocked._update_motion_state(STEP * 2.0, 300.0, point_won)
	var clocked_pose: Dictionary = clocked._select_pose(point_won)
	_expect(str(clocked_pose.get("key", "")) == "victory" and int(clocked_pose.get("frame", -1)) == 32, "the renderer clock should drive the burst when no result clock is published, got %s" % clocked_pose)
	clocked._update_motion_state(STEP, 300.0, {"boss_defeat_active": true})
	var restarted: Dictionary = clocked._select_pose({"boss_defeat_active": true})
	_expect(str(restarted.get("key", "")) == "defeat" and int(restarted.get("frame", -1)) == 0, "a new result should restart the renderer clock")


# A stage change replaces the previous boss's shared sheets through the
# production transition prewarm; the Stage 3 ball-contact sheet it installs must
# keep the shared 8-step clock that Yeonmyo and the Oktoseonja variant use.
func _verify_transition_prewarm() -> void:
	var resources: Object = BattleResources.new()
	resources.prewarm_boss_textures({"current_stage": 1})
	var done := false
	var deadline_msec := Time.get_ticks_msec() + 15000
	while Time.get_ticks_msec() < deadline_msec:
		done = bool(resources.prewarm_transition_textures_step({"current_stage": 3, "selected_character_type": "smasher"}))
		if done:
			break
		await process_frame
	_expect(done, "Stage 3 transition prewarm should complete; pending=%s" % resources.get_transition_texture_prewarm_debug_label())
	var cache: Dictionary = resources.get_resource_cache()
	var expected := {
		"boss_sprite_sheet": BattleBossSpritePaths.STAGE3_MENHERA_BOSS_WALK_PATH,
		"boss_attack_sheet": BattleBossSpritePaths.STAGE3_MENHERA_BOSS_ATTACK_PATH,
		"boss_hit_sprite_sheet": BattleBossSpritePaths.STAGE3_MENHERA_BOSS_ATTACK_PATH,
		"boss_dash_sheet": BattleBossSpritePaths.STAGE3_MENHERA_BOSS_DASH_PATH,
	}
	for key in expected:
		var texture: Variant = cache.get(key, null)
		var path := str((texture as Texture2D).resource_path) if texture is Texture2D else ""
		_expect(path == str(expected[key]), "Stage 3 transition prewarm should replace the stale %s with %s, got %s" % [key, expected[key], path])
	var context: Dictionary = SpriteContextBuilder.new().build_context(cache, "smasher")
	_expect(int(context.get("boss_hit_frame_count", 0)) == 8 and bool(context.get("boss_has_hit_sprite", false)), "the Stage 3 transition cache should keep the shared 8-step ball contact")
	resources.reset_transition_texture_prewarm()


func _verify_real_draw() -> void:
	var probe := DrawProbe.new()
	var renderer: Object = Stage3MenheraBossActorRenderer.new()
	renderer.prewarm_assets()
	probe.renderer = renderer
	var base := {"boss_pos": Vector2(330.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0), "boss_hitbox_height": 40.0}
	var trails := base.duplicate()
	trails["stage3_overdrive_trails"] = [{"center": Vector2(360.0, 76.0), "alpha": 0.5}, {"center": Vector2(372.0, 76.0), "alpha": 0.3}]
	trails["stage3_boss_red_ratio"] = 0.5
	trails["stage3_emotional_overdrive_active"] = true
	var snapshot := base.duplicate()
	snapshot["boss_soul_snapshot"] = true
	snapshot["boss_defeat_active"] = true
	var stunned := base.duplicate()
	stunned["active_item_boss_stun_active"] = true
	probe.contexts = [base, trails, snapshot, stunned]
	root.add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(probe.completed >= 4, "the renderer should draw every probe context inside a real _draw")
	probe.queue_free()
	await process_frame


func _runtime_context() -> Dictionary:
	return {
		"current_stage": 3,
		"ball_active": true,
		"waiting_for_serve": false,
		"ball_pos": Vector2(380.0, 360.0),
		"ball_vel": Vector2(2.0, -8.0),
		"boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"player_pos": Vector2(300.0, 700.0),
		"player_paddle_size": Vector2(155.0, 50.0),
		"dash_snapshot": {"active": false},
		"player_score": 0,
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
