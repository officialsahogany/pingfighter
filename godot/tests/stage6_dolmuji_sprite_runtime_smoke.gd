extends SceneTree

# 돌무지 장군(6층, 호환 id tetriser) 칠한 치비 고프레임 시트 계약 씰(2026-10-05, docs/sprites/stage6_dolmuji.md).

const Stage6TetriserActorRenderer := preload("res://scripts/stages/stage6/stage6_tetriser_actor_renderer.gd")
const Stage6TetriserBossActorRenderer := preload("res://scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")

const EXPECTED_PATHS := {
	"idle": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_idle_chibi_hf_v2_5x7.png",
	"walk": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_walk_chibi_hf_v2_4x6.png",
	"hit": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_hit_chibi_hf_v2_4x6.png",
	"cast_summon": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_cast_summon_chibi_hf_v2_5x6.png",
	"cast_roar": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_cast_roar_chibi_hf_v2_4x8.png",
	"cast_beam": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_cast_beam_chibi_hf_v2_6x6.png",
	"dash_left": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_dash_left_chibi_hf_v2_4x7.png",
	"dash_right": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_dash_right_chibi_hf_v2_4x6.png",
	"turn": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_turn_chibi_hf_v2_6x6.png",
	"stun": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_stun_chibi_hf_v2_5x8.png",
	"victory": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_victory_chibi_hf_v2_6x6.png",
	"victory_loop": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_victory_loop_chibi_hf_v2_6x7.png",
	"defeat": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_defeat_chibi_hf_v2_4x6.png",
	"defeat_slump": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_defeat_slump_chibi_hf_v2_3x4.png",
	"defeat_loop": "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_defeat_loop_chibi_hf_v2_6x7.png",
}
# (columns, rows, frames) from docs/art_candidates/dolmuji_chibi_highframe_20261005/dolmuji_chibi_highframe_runtime_manifest_v2.json.
const EXPECTED_GRIDS := {
	"idle": Vector3i(5, 7, 35),
	"walk": Vector3i(4, 6, 23),
	"hit": Vector3i(4, 6, 21),
	"cast_summon": Vector3i(5, 6, 29),
	"cast_roar": Vector3i(4, 8, 31),
	"cast_beam": Vector3i(6, 6, 36),
	"dash_left": Vector3i(4, 7, 28),
	"dash_right": Vector3i(4, 6, 22),
	"turn": Vector3i(6, 6, 36),
	"stun": Vector3i(5, 8, 40),
	"victory": Vector3i(6, 6, 36),
	"victory_loop": Vector3i(6, 7, 42),
	"defeat": Vector3i(4, 6, 23),
	"defeat_slump": Vector3i(3, 4, 11),
	"defeat_loop": Vector3i(6, 7, 41),
}
const MANIFEST_ANCHOR := Vector2(159.583, 268.75)
const PORTAL_PATH := "res://assets/sprites/bosses/stage6_dolmuji/dolmuji_victory_portal_chibi_hf_v2_4x2.png"
const RENDERER_PATH := "res://scripts/stages/stage6/stage6_tetriser_boss_actor_renderer.gd"

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_paths_and_grid()
	_verify_staged_prewarm()
	_verify_priority()
	_verify_skill_casts()
	_verify_hit_and_dash_progress()
	_verify_loop_clocks_and_turn()
	_verify_result_reactions()
	_verify_draw_uses_declared_cells()
	_verify_source_contracts()
	if _failures.is_empty():
		print("stage6_dolmuji_sprite_runtime_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_paths_and_grid() -> void:
	var renderer: Object = Stage6TetriserBossActorRenderer.new()
	var paths: Dictionary = renderer.get_debug_sheet_paths()
	_expect(paths.size() == EXPECTED_PATHS.size(), "Dolmuji should expose exactly its fifteen high-frame sheet paths")
	for key_value in EXPECTED_PATHS:
		var key := str(key_value)
		var expected_path := str(EXPECTED_PATHS[key])
		_expect(str(paths.get(key, "")) == expected_path, "%s should use its Stage 6 Dolmuji path" % key)
		_expect(FileAccess.file_exists(expected_path), "%s runtime sheet should exist" % key)
		_expect(FileAccess.file_exists(expected_path + ".import"), "%s should ship its import settings" % key)
	var order: Array = Stage6TetriserBossActorRenderer.STATE_ORDER
	_expect(order.size() == EXPECTED_PATHS.size(), "STATE_ORDER should list every sheet once (the shell prewarm seal walks it)")
	for key_value in order:
		_expect(EXPECTED_PATHS.has(str(key_value)), "STATE_ORDER key %s should be a declared sheet" % str(key_value))
	var grid: Dictionary = renderer.get_debug_grid_contract()
	var grids: Dictionary = grid.get("motion_grids", {})
	_expect(grids.size() == EXPECTED_GRIDS.size(), "every Dolmuji sheet should declare its grid")
	for key_value in EXPECTED_GRIDS:
		var key := str(key_value)
		_expect(grids.get(key, Vector3i.ZERO) == EXPECTED_GRIDS[key], "%s grid should match the pack manifest" % key)
	_expect(grid.get("draw_size", Vector2.ZERO) == Vector2(128.0, 128.0), "the body rect stays 128x128 for status overlays and the wide layout")
	_expect(is_equal_approx(float(grid.get("source_cell_size", 0.0)), 320.0), "cells are the 768px camera at 320px")
	_expect((grid.get("source_ground_anchor", Vector2.ZERO) as Vector2).distance_to(MANIFEST_ANCHOR) < 0.01, "the feet anchor should be the manifest's runtime ground anchor")
	# 한 배율·한 발 앵커: 몸 중심 (200,100) 이면 기준 자세 발은 그 55px 아래에 온다.
	var cell_draw := float(grid.get("cell_draw_size", 0.0))
	var cell_scale := cell_draw / 320.0
	var sheet_rect: Rect2 = renderer.get_debug_sheet_target_rect(Vector2(200.0, 100.0), Vector2(128.0, 128.0))
	var feet: Vector2 = sheet_rect.position + MANIFEST_ANCHOR * cell_scale
	_expect(feet.distance_to(Vector2(200.0, 155.0)) < 0.01, "the anchor feet should land 55px below the body centre, got %s" % str(feet))
	_expect(sheet_rect.size.is_equal_approx(Vector2(cell_draw, cell_draw)), "every cell draws at one size, got %s" % str(sheet_rect.size))
	# 천하대장군: 몸 사각형이 두 배면 칸과 발 거리도 두 배다.
	var giant: Rect2 = renderer.get_debug_sheet_target_rect(Vector2(200.0, 100.0), Vector2(256.0, 256.0))
	var giant_feet: Vector2 = giant.position + MANIFEST_ANCHOR * cell_scale * 2.0
	_expect(giant.size.is_equal_approx(Vector2(cell_draw, cell_draw) * 2.0) and giant_feet.distance_to(Vector2(200.0, 210.0)) < 0.01, "the super scale grows the cell and the feet offset with the body")
	# 몸 높이: 기준 자세(정지 0번 칸)가 보스 기준 86~96px 안이어야 한다.
	var idle_box: Array = [67, 54, 252, 268]
	var body_px := (float(idle_box[3]) - float(idle_box[1])) * cell_scale
	_expect(body_px >= 86.0 and body_px <= 96.0, "the anchor body should be 86-96 game px tall, got %.1f" % body_px)
	_expect(BattleBossSpritePaths.STAGE6_TETRISER_BOSS_VICTORY_PATH == PORTAL_PATH, "the continue portal should be the Dolmuji laugh portal")
	_expect(FileAccess.file_exists(PORTAL_PATH) and FileAccess.file_exists(PORTAL_PATH + ".import"), "the continue portal sheet and its import should exist")


func _verify_staged_prewarm() -> void:
	var renderer: Object = Stage6TetriserBossActorRenderer.new()
	for step in range(EXPECTED_PATHS.size()):
		var done: bool = bool(renderer.prewarm_assets_step())
		var textures_value: Variant = renderer.get("_textures")
		var texture_count := (textures_value as Dictionary).size() if textures_value is Dictionary else -1
		_expect(texture_count == step + 1, "boss prewarm step %d should load exactly one texture" % step)
		_expect(done == (step == EXPECTED_PATHS.size() - 1), "boss prewarm completion should follow the last sheet")
	_expect(bool(renderer.get("_loaded")), "the boss renderer should report loaded after one step per sheet")
	var textures: Dictionary = renderer.get("_textures")
	for key_value in EXPECTED_PATHS:
		var key := str(key_value)
		var texture_value: Variant = textures.get(key, null)
		_expect(texture_value is Texture2D, "%s should load as Texture2D" % key)
		if texture_value is Texture2D:
			var expected_grid: Vector3i = EXPECTED_GRIDS[key]
			_expect((texture_value as Texture2D).get_size() == Vector2(expected_grid.x, expected_grid.y) * 320.0, "%s should match its declared grid of 320px cells" % key)
			# load_texture 는 개발 실행에서 원본 PNG 를 비압축 ImageTexture 로 푼다(홍련 실측 VRAM 4배, 7f99f3f10).
			_expect(not (texture_value is ImageTexture), "%s should be the imported BPTC texture, not a decoded ImageTexture" % key)
	var status: Dictionary = renderer.get_asset_status()
	for key_value in EXPECTED_PATHS:
		_expect(bool(status.get("stage6_tetriser_" + str(key_value), false)), "%s asset status should be truthful after prewarm" % str(key_value))
	_expect(renderer.get_debug_source_rect("idle", 0) == Rect2(0.0, 0.0, 320.0, 320.0), "idle cell 0 should be the first 320px cell")
	var idle_grid: Vector3i = EXPECTED_GRIDS["idle"]
	var last := idle_grid.z - 1
	@warning_ignore("integer_division")
	var last_rect := Rect2(float(last % idle_grid.x) * 320.0, float(last / idle_grid.x) * 320.0, 320.0, 320.0)
	_expect(renderer.get_debug_source_rect("idle", last) == last_rect, "the last idle cell should follow the declared row-major grid")
	_expect(renderer.get_debug_source_rect("idle", 999) == last_rect, "cells past the declared count clamp to the last cell")
	# 부모 액터 스텝 체인이 보스 자식을 끝까지 데운다(첫 전투 프레임 동기 디코드 방지).
	var actor: Object = Stage6TetriserActorRenderer.new()
	actor.prewarm_assets()
	var child: Object = actor.get("boss_renderer")
	_expect(bool(child.get("_loaded")) and (child.get("_textures") as Dictionary).size() == EXPECTED_PATHS.size(), "the Stage 6 actor prewarm chain should warm every boss sheet")


func _verify_priority() -> void:
	var renderer: Object = Stage6TetriserBossActorRenderer.new()
	var context := {
		"boss_defeat_active": true,
		"boss_victory_active": true,
		"active_item_boss_stun_active": true,
		"boss_dash_active": true,
		"stage6_tetriser_laser": {"state": "charging", "progress": 0.5},
		"stage6_tetriser_super_intro": true,
		"stage6_tetriser_guard_blocks": [{"state": "assembling"}],
		"boss_hit_active": true,
		"boss_hit_progress": 0.5,
		"boss_is_walking": true,
		"boss_facing": -1,
	}
	_expect(_pose_key(renderer, context) == "defeat", "defeat should outrank every Dolmuji pose")
	context["boss_defeat_active"] = false
	_expect(_pose_key(renderer, context) == "victory", "victory should outrank stun, dash, casts, strikes and walk")
	context["boss_victory_active"] = false
	_expect(_pose_key(renderer, context) == "stun", "stun should outrank dash, casts, strikes and walk")
	context["active_item_boss_stun_active"] = false
	_expect(_pose_key(renderer, context) == "dash_left", "a left-facing dash should outrank casts and strikes with the left dash sheet")
	context["boss_dash_active"] = false
	_expect(_pose_key(renderer, context) == "cast_beam", "the laser should outrank the other casts")
	context.erase("stage6_tetriser_laser")
	_expect(_pose_key(renderer, context) == "cast_roar", "the super intro roar should outrank the stone summon")
	context["stage6_tetriser_super_intro"] = false
	context["stage6_tetriser_crystal_shield_phase"] = "forming"
	_expect(_pose_key(renderer, context) == "cast_roar", "the forming crystal shield should roar too")
	context["stage6_tetriser_crystal_shield_phase"] = "active"
	_expect(_pose_key(renderer, context) == "cast_summon", "assembling stones should outrank the plain strike")
	context["stage6_tetriser_guard_blocks"] = [{"state": "active"}]
	_expect(_pose_key(renderer, context) == "hit", "the strike should outrank walk")
	context["boss_hit_active"] = false
	var walk_pose: Dictionary = renderer.get_debug_selected_pose(context)
	_expect(str(walk_pose.get("key", "")) == "walk", "movement should use the one frontal walk sheet")
	_expect(not walk_pose.has("flip_h"), "the frontal walk must not request runtime mirroring")
	context["boss_is_walking"] = false
	_expect(_pose_key(renderer, context) == "idle", "idle should remain the final priority fallback")
	for source in ["status_boss_stun_active", "ragnarok_hammer_boss_stun_active", "boss_electric_stun_active"]:
		_expect(_pose_key(renderer, {source: true, "boss_dash_active": true}) == "stun", "%s should stun the boss" % source)
	_expect(_pose_key(renderer, {"boss_dash_active": true, "boss_facing": 1}) == "dash_right", "a right-facing dash should use the right dash sheet")
	var paths: Dictionary = renderer.get_debug_sheet_paths()
	_expect(not paths.has("attack") and not paths.has("dash"), "the retired 2026-09-25 attack and single dash sheets should be gone")


func _verify_skill_casts() -> void:
	var renderer: Object = Stage6TetriserBossActorRenderer.new()
	var fire_cell := int(Stage6TetriserBossActorRenderer.BEAM_FIRE_CELL)
	var beam_count: int = EXPECTED_GRIDS["cast_beam"].z
	_expect(fire_cell > 0 and fire_cell < beam_count, "the beam sheet should split charge and fire cells")
	_expect(_pose_frame(renderer, {"stage6_tetriser_laser": {"state": "charging", "progress": 0.0}}) == 0, "the laser charge should start crouching on cell 0")
	_expect(_pose_frame(renderer, {"stage6_tetriser_laser": {"state": "charging", "progress": 0.999}}) == fire_cell - 1, "the charge should end on the last gathering cell")
	_expect(_pose_frame(renderer, {"stage6_tetriser_laser": {"state": "firing", "progress": 0.0}}) == fire_cell, "the beam should fire from the push cell")
	_expect(_pose_frame(renderer, {"stage6_tetriser_laser": {"state": "firing", "progress": 0.999}}) == beam_count - 1, "the firing window should end standing back up")
	_expect(_pose_key(renderer, {"stage6_tetriser_laser": {}}) == "idle", "an idle laser (empty dict) should not hold the beam pose")
	# 천하대장군 등장 포효는 렌더러 시계(0.6초), 수정 방패 형성 포효는 형성 진행도(1.8초).
	var roar_count: int = EXPECTED_GRIDS["cast_roar"].z
	_expect(is_equal_approx(float(Stage6TetriserBossActorRenderer.SUPER_INTRO_SEC), 0.6), "the roar should span the 0.6 s super intro")
	renderer.set("_roar_time", 0.3)
	_expect(_pose_frame(renderer, {"stage6_tetriser_super_intro": true}) == int(floor(0.5 * roar_count)), "the super intro roar should follow its clock")
	renderer.set("_roar_time", 0.0)
	_expect(_pose_frame(renderer, {"stage6_tetriser_crystal_shield_phase": "forming", "stage6_tetriser_crystal_shield_progress": 0.999}) == roar_count - 1, "the crystal shield roar should follow the formation progress")
	_expect(_pose_key(renderer, {"stage6_tetriser_crystal_shield_phase": "active"}) == "idle", "an active crystal shield should not hold the roar")
	# 돌방패·낙석 조립 1.0초 동안 두 주먹 내려찍기를 한 번 하고, 조립이 그보다 오래 이어지면 다른 포즈로 돌아간다.
	var summon_count: int = EXPECTED_GRIDS["cast_summon"].z
	var tetromino_constants: Dictionary = (load("res://scripts/stages/stage6/stage6_tetriser_tetromino_state.gd") as GDScript).get_script_constant_map()
	_expect(is_equal_approx(float(Stage6TetriserBossActorRenderer.SUMMON_CAST_SEC), float(tetromino_constants.get("ASSEMBLY_TOTAL_SEC", -1.0))), "the slam should span the falling-stone assembly too")
	var stones := {"stage6_tetriser_tetrominoes": [{"state": "falling"}, {"state": "assembling"}]}
	_expect(_pose_key(renderer, stones) == "cast_summon" and _pose_frame(renderer, stones) == 0, "assembling falling stones should start the slam")
	renderer.set("_summon_time", 0.5)
	_expect(_pose_frame(renderer, stones) == int(floor(0.5 * summon_count)), "the slam should follow its clock")
	renderer.set("_summon_time", 1.2)
	_expect(_pose_key(renderer, stones) == "idle", "stones still assembling after the slam should not freeze the boss on its last cell")
	renderer.set("_summon_time", 0.0)
	renderer.call("_update_motion_state", 0.016, 100.0, {})
	renderer.call("_update_motion_state", 0.4, 100.0, stones)
	_expect(is_equal_approx(float(renderer.get("_summon_time")), 0.4), "the slam clock should run while stones assemble")
	renderer.call("_update_motion_state", 0.1, 100.0, {"stage6_tetriser_tetrominoes": [{"state": "falling"}]})
	_expect(is_equal_approx(float(renderer.get("_summon_time")), 0.0), "the slam clock should restart once nothing assembles")
	renderer.call("_update_motion_state", 0.2, 100.0, {"stage6_tetriser_super_intro": true})
	_expect(is_equal_approx(float(renderer.get("_roar_time")), 0.2), "the roar clock should run during the super intro")


func _verify_hit_and_dash_progress() -> void:
	var renderer: Object = Stage6TetriserBossActorRenderer.new()
	var hit_count: int = EXPECTED_GRIDS["hit"].z
	_expect(_pose_frame(renderer, {"boss_hit_active": true, "boss_hit_progress": 0.0}) == 0, "the strike should begin on its wind-up cell")
	_expect(_pose_frame(renderer, {"boss_hit_active": true, "boss_hit_progress": 0.5}) == 10, "the shared contact moment should meet the punch cell")
	_expect(_pose_frame(renderer, {"boss_hit_active": true, "boss_hit_progress": 0.999}) == hit_count - 1, "the strike must play through the recovery to its last cell")
	var prev := -1
	for i in range(11):
		var f := _pose_frame(renderer, {"boss_hit_active": true, "boss_hit_progress": float(i) / 10.0 * 0.999})
		_expect(f >= prev, "strike cells should advance monotonically (step %d)" % i)
		prev = f
	# 공유 단계 번호만 있을 때: 8단계 x 0.075초.
	_expect(_pose_frame(renderer, {"boss_hit_active": true, "boss_hit_frame": 4}) == int(floor(0.5 * hit_count)), "the shared hit step should map onto the cells")
	for key in ["dash_left", "dash_right"]:
		var facing := -1 if key == "dash_left" else 1
		var segments: Vector2i = Stage6TetriserBossActorRenderer.DASH_SEGMENT_CELLS[key]
		var count: int = EXPECTED_GRIDS[key].z
		_expect(segments.x > 0 and segments.y > segments.x and segments.y < count, "%s segments should split lean, lunge and stand-up" % key)
		_expect(_pose_frame(renderer, {"boss_dash_active": true, "boss_facing": facing, "boss_dash_progress": 0.0}) == 0, "%s should start leaning in" % key)
		var lunge := _pose_frame(renderer, {"boss_dash_active": true, "boss_facing": facing, "boss_dash_progress": 0.5})
		_expect(lunge >= segments.x and lunge < segments.y, "%s mid-dash should hold the lunge cells" % key)
		_expect(_pose_frame(renderer, {"boss_dash_active": true, "boss_facing": facing, "boss_dash_progress": 0.999}) == count - 1, "%s should end standing back up" % key)
		var held := _pose_frame(renderer, {"boss_dash_active": true, "boss_facing": facing})
		_expect(held >= segments.x and held < segments.y, "%s without progress should loop the held lunge" % key)


func _verify_loop_clocks_and_turn() -> void:
	var renderer: Object = Stage6TetriserBossActorRenderer.new()
	renderer.set("_textures", {"turn": PlaceholderTexture2D.new()})
	var idle_count: int = EXPECTED_GRIDS["idle"].z
	var idle_cycle := float(Stage6TetriserBossActorRenderer.IDLE_CYCLE_SEC)
	_expect(_pose_frame(renderer, {}) == 0, "idle should start on its first cell")
	renderer.set("_idle_time", idle_cycle * 0.37)
	var idle_mid := _pose_frame(renderer, {})
	_expect(idle_mid == int(floor(0.37 * idle_count)) and idle_mid > 0, "idle should advance by its loop clock")
	renderer.set("_idle_time", idle_cycle * 1.37)
	_expect(_pose_frame(renderer, {}) == idle_mid, "idle should loop every cycle")
	renderer.set("_idle_time", 0.0)
	# 방향이 0.08초 넘게 바뀌면 회전, 짧게 바뀌었다 돌아오면 회전 없음.
	renderer.call("_update_motion_state", 0.016, 100.0, {})
	renderer.call("_update_motion_state", 0.016, 102.0, {})
	_expect(not bool(renderer.get("_turn_active")), "moving the way he already faces should not twirl")
	renderer.call("_update_motion_state", 0.04, 99.0, {})
	renderer.call("_update_motion_state", 0.03, 102.0, {})
	_expect(not bool(renderer.get("_turn_active")), "a reversal shorter than the hold should not twirl")
	renderer.call("_update_motion_state", 0.05, 99.0, {})
	renderer.call("_update_motion_state", 0.05, 96.0, {})
	_expect(bool(renderer.get("_turn_active")), "a held reversal should play the turn")
	_expect(_pose_key(renderer, {"boss_is_walking": true}) == "turn", "the turn should outrank walk")
	_expect(int(renderer.get("_facing")) == -1, "the turn should land facing the new direction")
	# 돌무지의 방향 전환은 맷돌처럼 돌이 하나씩 갈리는 0.7초 동작이다(다른 보스의 0.48초 회전보다 무겁다).
	var turn_sec := float(Stage6TetriserBossActorRenderer.TURN_DURATION_SEC)
	_expect(is_equal_approx(turn_sec, 0.7), "the millstone grind should take 0.7 s")
	for _i in range(int(ceil(turn_sec / 0.05)) - 2):
		renderer.call("_update_motion_state", 0.05, 96.0, {})
	_expect(bool(renderer.get("_turn_active")), "the turn should still play just before its duration")
	for _i in range(3):
		renderer.call("_update_motion_state", 0.05, 96.0, {})
	_expect(not bool(renderer.get("_turn_active")), "the turn should end after its duration")
	# 레이저처럼 몸을 가리는 포즈 중에 바뀐 방향은 회전 없이 조용히 바뀐다.
	renderer.call("reset")
	renderer.call("_update_motion_state", 0.016, 100.0, {})
	var firing := {"stage6_tetriser_laser": {"state": "firing", "progress": 0.3}}
	renderer.call("_update_motion_state", 0.05, 97.0, firing)
	renderer.call("_update_motion_state", 0.05, 94.0, firing)
	_expect(not bool(renderer.get("_turn_active")) and int(renderer.get("_facing")) == -1, "a reversal hidden by the laser should re-face without a late turn")


func _verify_result_reactions() -> void:
	var renderer: Object = Stage6TetriserBossActorRenderer.new()
	var delay := float(Stage6TetriserBossActorRenderer.MATCH_DEFEAT_SLUMP_DELAY_SEC)
	var scoreboard_constants: Dictionary = (load("res://scripts/hud/scoreboard_state.gd") as GDScript).get_script_constant_map()
	_expect(is_equal_approx(delay, float(scoreboard_constants.get("SCOREBOARD_TOTAL_DURATION", -1.0)) + 0.05), "the sit-down should wait until the point's scoreboard has closed")
	var victory_count: int = EXPECTED_GRIDS["victory"].z
	var won := {"boss_victory_active": true, "boss_result_elapsed": 0.0}
	_expect(_pose_key(renderer, won) == "victory" and _pose_frame(renderer, won) == 0, "a won point should start the hop")
	won["boss_result_elapsed"] = 0.72
	_expect(_pose_frame(renderer, won) == int(floor(0.5 * victory_count)), "the hop and flex should follow the result clock over 1.44 s")
	won["boss_result_elapsed"] = 1.5
	_expect(_pose_key(renderer, won) == "victory_loop", "after the flex he should keep laughing on the loop")
	var lost := {"boss_defeat_active": true, "boss_result_elapsed": delay - 0.05}
	_expect(_pose_key(renderer, lost) == "defeat", "a lost point should end standing")
	lost["boss_result_elapsed"] = delay + 0.3
	_expect(_pose_key(renderer, lost) == "defeat_slump", "only the match-end loot phase should reach the sit-down")
	lost["boss_result_elapsed"] = delay + 1.0
	_expect(_pose_key(renderer, lost) == "defeat_loop", "after sitting down he should sulk on the loop")
	# 결과 소유자가 시계를 내지 않으면 렌더러 시계가 대신하고, 결과가 바뀌면 0부터 다시 잰다.
	var clocked: Object = Stage6TetriserBossActorRenderer.new()
	var ctx := {"boss_victory_active": true}
	clocked.call("_update_motion_state", 0.016, 100.0, ctx)
	for _i in range(8):
		clocked.call("_update_motion_state", 0.1, 100.0, ctx)
	var own_clock := float(clocked.get("_result_time"))
	_expect(absf(own_clock - 0.8) < 0.0001, "the renderer's result clock should run while the result lasts")
	_expect(_pose_frame(clocked, ctx) == int(floor(own_clock / 1.44 * victory_count)) and _pose_frame(clocked, ctx) > 0, "without a published result clock the renderer's own clock should drive the hop")
	var lost_ctx := {"boss_defeat_active": true}
	clocked.call("_update_motion_state", 0.1, 100.0, lost_ctx)
	_expect(_pose_key(clocked, lost_ctx) == "defeat" and _pose_frame(clocked, lost_ctx) == 0, "a new result should restart the renderer clock")


# 생산 draw() 는 고른 칸의 선언 영역을 그린다(텍스처 크기 추론 없음).
func _verify_draw_uses_declared_cells() -> void:
	var source := FileAccess.get_file_as_string(RENDERER_PATH)
	var frame_source := _source_section(source, "func _draw_frame(", "func _get_cell_rect(")
	_expect(frame_source.contains("var src := _get_cell_rect(key, frame)"), "the drawn region should be the declared cell of the selected key")
	_expect(not frame_source.contains("tex_size") and not frame_source.contains("get_size()"), "the drawn region must not be inferred from the texture size")
	var renderer: Object = Stage6TetriserBossActorRenderer.new()
	renderer.prewarm_assets()
	var idle_texture: Texture2D = (renderer.get("_textures") as Dictionary).get("idle", null)
	_expect(idle_texture != null, "idle should be loaded for the fallback leg")
	# 키가 없으면 정지 시트의 같은 칸 번호(정지 칸 수로 자름)로 떨어진다.
	var textures: Dictionary = (renderer.get("_textures") as Dictionary).duplicate()
	textures.erase("cast_beam")
	renderer.set("_textures", textures)
	var idle_count: int = EXPECTED_GRIDS["idle"].z
	_expect(renderer.get_debug_source_rect("cast_beam", 3) == Rect2(), "a missing sheet should have no source rect of its own")
	_expect(renderer.call("_get_cell_rect", "idle", 999) == renderer.call("_get_cell_rect", "idle", idle_count - 1), "the idle fallback should clamp to its own grid")


func _verify_source_contracts() -> void:
	var source := FileAccess.get_file_as_string(RENDERER_PATH)
	var draw_source := _source_section(source, "func draw(", "func get_visual_rect(")
	_expect(draw_source.contains("var state: String = _select_state(context)"), "draw() should keep the state selection line the hit-flash lane builds on")
	_expect(draw_source.contains("_frame_for_state(state, context)"), "draw() should keep the frame-for-state call the hit-flash lane binds")
	_expect(source.contains("_enraged_glow = BossEnragedVisual.glow_modulate(context)"), "the tower rage glow should still be captured before the body draw")
	_expect(source.contains("BossEnragedVisual.draw_body_region(canvas, _enraged_glow, texture, _sheet_target_rect(center, draw_size), src, _enraged_body_modulate)"), "the body should still draw through the rage-glow helper")
	_expect(not source.contains("ProjectResourceLoader.load_texture("), "sheets should load only as imported textures")
	_expect(source.contains("ProjectResourceLoader.load_imported_texture("), "sheets should load through the imported texture path")
	_expect(not source.contains("_draw_flipped") and not source.contains("flip_h"), "the frontal set must not mirror at runtime")


func _pose_frame(renderer: Object, context: Dictionary) -> int:
	return int(renderer.get_debug_selected_pose(context).get("frame", -1))


func _pose_key(renderer: Object, context: Dictionary) -> String:
	return str(renderer.get_debug_selected_pose(context).get("key", ""))


func _source_section(source: String, start_marker: String, end_marker: String) -> String:
	var start_index := source.find(start_marker)
	if start_index < 0:
		return ""
	var end_index := source.find(end_marker, start_index + start_marker.length())
	if end_index < 0:
		return source.substr(start_index)
	return source.substr(start_index, end_index - start_index)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
