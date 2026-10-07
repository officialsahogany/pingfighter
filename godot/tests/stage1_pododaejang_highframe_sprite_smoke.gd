extends SceneTree

# 1층 포도대장(변형 podo) 칠한 치비 고프레임 렌더러 계약 씰 (2026-10-08, docs/sprites/stage1_pododaejang.md).
# 실제 포승줄·포졸 부르기 상태의 그리기 키, 선택 우선순위·시계, 발선 배치, 줄이 나가는 주먹 자리,
# 1층 보스 렌더러 위임, 승리 하이라이트 걷기, 그리기 중 읽기 금지를 본다.

const Highframe := preload("res://scripts/stages/stage1/stage1_pododaejang_highframe_renderer.gd")
const DaljiHighframe := preload("res://scripts/stages/stage1/stage1_dalji_highframe_renderer.gd")
const ArrestRopeState := preload("res://scripts/stages/stage1/stage1_pododaejang_arrest_rope_skill_state.gd")
const PatrolGuardsState := preload("res://scripts/stages/stage1/stage1_pododaejang_patrol_guards_skill_state.gd")
const Stage1BossActorRenderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const HighlightResolver := preload("res://scripts/core/victory_highlight_actor_resolver.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")

# (columns, rows, frames) from
# docs/art_candidates/pododaejang_chibi_highframe_20261008/pododaejang_chibi_highframe_runtime_manifest_v1.json.
const EXPECTED_GRIDS := {
	"idle": Vector3i(4, 5, 19),
	"walk": Vector3i(4, 7, 26),
	"hit": Vector3i(4, 7, 26),
	"rope_throw": Vector3i(4, 7, 26),
	"rope_haul": Vector3i(4, 8, 32),
	"summon": Vector3i(5, 7, 35),
	"dash_left": Vector3i(4, 4, 16),
	"dash_right": Vector3i(4, 6, 22),
	"turn": Vector3i(5, 5, 25),
	"stun": Vector3i(6, 8, 48),
	"victory": Vector3i(4, 7, 27),
	"victory_loop": Vector3i(6, 7, 42),
	"defeat": Vector3i(4, 6, 23),
	"defeat_slump": Vector3i(4, 6, 24),
	"defeat_loop": Vector3i(4, 5, 20),
}
const MANIFEST_ANCHOR := Vector2(157.917, 274.167)
# The manifest's alpha box of the idle sheet's first cell (the front-step anchor).
const ANCHOR_IDLE_BOX := [93, 49, 226, 274]
const RENDERER_PATH := "res://scripts/stages/stage1/stage1_pododaejang_highframe_renderer.gd"
const BOSS_RENDERER_PATH := "res://scripts/stages/stage1/stage1_boss_actor_renderer.gd"
const SKILL_RENDERER_PATH := "res://scripts/stages/stage1/stage1_pododaejang_skill_renderer.gd"

var _failures: Array[String] = []


# The production boss renderer draws only inside a CanvasItem's own _draw().
class DrawProbe:
	extends Node2D
	var actor: Object
	var context: Dictionary = {}
	var drawn := 0
	func _draw() -> void:
		actor.draw(self, context, Vector2.ZERO)
		drawn += 1


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_paths_and_grids()
	_verify_staged_prewarm()
	_verify_geometry()
	_verify_priority()
	_verify_rope_throw_and_haul()
	_verify_summon()
	_verify_hit_and_dash()
	_verify_loops_and_turn()
	_verify_results()
	await _verify_boss_renderer_delegation()
	_verify_highlight_walk()
	_verify_no_load_in_draw()
	_verify_source_contracts()
	if _failures.is_empty():
		print("stage1_pododaejang_highframe_sprite_smoke: ok poses=%d cells=%d" % [EXPECTED_GRIDS.size(), _total_cells()])
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_paths_and_grids() -> void:
	_expect(Highframe.POSE_KEYS.size() == EXPECTED_GRIDS.size(), "the renderer should list fifteen poses")
	for key_value in EXPECTED_GRIDS:
		var key := str(key_value)
		var grid: Vector3i = EXPECTED_GRIDS[key]
		_expect(Highframe.POSE_KEYS.has(key), "%s should be a renderer pose" % key)
		_expect(Highframe.MOTION_GRIDS.get(key, Vector3i.ZERO) == grid, "%s grid should match the pack manifest" % key)
		var path := str(Highframe.POSE_PATHS.get(key, ""))
		_expect(path.ends_with("pododaejang_%s_chibi_hf_v1_%dx%d.png" % [key, grid.x, grid.y]), "%s should use its v1 high-frame path, got %s" % [key, path])
		_expect(FileAccess.file_exists(path) and FileAccess.file_exists(path + ".import"), "%s sheet and its import settings should exist" % key)
	_expect(Highframe.SOURCE_GROUND_ANCHOR.distance_to(MANIFEST_ANCHOR) < 0.01, "the feet anchor should be the manifest's runtime ground anchor")
	_expect(is_equal_approx(Highframe.SOURCE_CELL_SIZE, 320.0), "cells are the 768px camera at 320px")
	# 공 접촉 시트는 boss_attack_sheet 에 실리므로 정사각이면 안 된다(정사각이면 공용 공 접촉이 16 x 0.045초로 바뀐다).
	var hit: Vector3i = EXPECTED_GRIDS["hit"]
	_expect(hit.x != hit.y and BattleBossSpritePaths.PODODAEJANG_BOSS_ATTACK_PATH == Highframe.POSE_PATHS["hit"], "the ball-contact atlas feeds boss_attack_sheet and must stay non-square")
	# 이어하기 화면은 boss_victory_sheet 를 4x2 로 자르고, 포도대장은 이제 따로 격자를 선언하지 않는다.
	_expect(BattleBossSpritePaths.PODODAEJANG_BOSS_VICTORY_PATH.ends_with("pododaejang_victory_portal_chibi_hf_v1_4x2.png") and FileAccess.file_exists(BattleBossSpritePaths.PODODAEJANG_BOSS_VICTORY_PATH), "the continue portal should be the 4x2 laugh sheet")
	_expect(not BattleBossSpritePaths.CONTINUE_VICTORY_SHEET_GRIDS.has(BattleBossSpritePaths.PODODAEJANG_BOSS_VICTORY_PATH), "the 4x2 portal needs no continue-screen grid declaration")
	for key in Highframe.POSE_PATHS:
		_expect(str(Highframe.POSE_PATHS[key]).find("pododaejang_boss_") < 0, "%s should not point at a retired 2026-06 sheet" % str(key))
	_expect(Highframe.ROPE_THROW_RELEASE_CELL == _count("rope_throw") - 1, "the rope throw's release cell should be its last cell, the haul stance")
	_expect(is_equal_approx(Highframe.ROPE_THROW_RELEASE_PROGRESS, ArrestRopeState.ROPE_RELEASE_PROGRESS), "the sheet's release and the drawn rope's release should be one moment")


func _verify_staged_prewarm() -> void:
	var renderer := Highframe.new()
	var textures: Dictionary = renderer.get("_textures")
	for step in range(Highframe.POSE_KEYS.size()):
		var done := renderer.prewarm_assets_step()
		_expect(not done and textures.size() == step + 1, "prewarm step %d should load exactly one sheet" % step)
	_expect(renderer.prewarm_assets_step(), "prewarm should report done after the last sheet")
	for key_value in EXPECTED_GRIDS:
		var key := str(key_value)
		var texture: Variant = textures.get(key, null)
		var grid: Vector3i = EXPECTED_GRIDS[key]
		_expect(texture is Texture2D and (texture as Texture2D).get_size() == Vector2(grid.x, grid.y) * 320.0, "%s should match its declared grid of 320px cells" % key)
		_expect(not (texture is ImageTexture), "%s should be the imported BPTC texture, not a decoded ImageTexture" % key)
	var status: Dictionary = renderer.get_asset_status()
	for key_value in EXPECTED_GRIDS:
		_expect(bool(status.get(str(key_value), false)), "%s asset status should be truthful after prewarm" % str(key_value))


# 발선: 달지·각시탈과 같은 줄(히트박스 가운데 아래 95px). 포도대장 문맥은 시각 중심이 30px 아래라 65px 를 더한다.
func _verify_geometry() -> void:
	var renderer := Highframe.new()
	_expect(is_equal_approx(Highframe.VISUAL_CENTER_Y_OFFSET + Highframe.FOOT_BELOW_CENTER, 25.0 + DaljiHighframe.FOOT_BELOW_CENTER), "the feet should stand on Dalji's feet line on the same floor")
	var center := Vector2(400.0, 90.0)
	var placed: Dictionary = renderer.place(center, Highframe.DRAW_SIZE)
	var rect: Rect2 = placed["sprite_rect"]
	var scale := Highframe.CELL_DRAW_SIZE / Highframe.SOURCE_CELL_SIZE
	var feet := rect.position + Highframe.SOURCE_GROUND_ANCHOR * scale
	_expect(feet.distance_to(center + Vector2(0.0, Highframe.FOOT_BELOW_CENTER)) < 0.01, "the anchor feet should land on the feet line, got %s" % str(feet))
	_expect(rect.size.is_equal_approx(Vector2(Highframe.CELL_DRAW_SIZE, Highframe.CELL_DRAW_SIZE)), "every cell draws at one size")
	var body: Rect2 = placed["body_rect"]
	_expect(is_equal_approx(body.get_center().x, center.x) and is_equal_approx(body.end.y, feet.y + Highframe.BODY_RECT_SIZE.y - Highframe.BODY_RECT_TOP_ABOVE_FEET), "the shadow/status body rect should stand on the feet")
	var star: Vector2 = placed["stun_star_center"]
	_expect(rect.has_point(star) and star.y < feet.y - 90.0, "stun stars should orbit the drawn gat")
	var small: Dictionary = renderer.place(center, Highframe.DRAW_SIZE * 0.5)
	var small_rect: Rect2 = small["sprite_rect"]
	var small_feet := small_rect.position + Highframe.SOURCE_GROUND_ANCHOR * scale * 0.5
	_expect(small_rect.size.is_equal_approx(rect.size * 0.5) and small_feet.distance_to(center + Vector2(0.0, Highframe.FOOT_BELOW_CENTER * 0.5)) < 0.01, "the boss shrink should scale the cell and the feet offset together")
	# 기준 자세(정지 0번 칸) 몸 키: 보스 기준 86~96px(옛 256px 시트 99~100px, 가로 14% 눌림).
	var body_px := (float(ANCHOR_IDLE_BOX[3]) - float(ANCHOR_IDLE_BOX[1])) * scale
	_expect(body_px >= 86.0 and body_px <= 96.0, "the anchor body should sit in the boss standard's 86-96 game px, got %.1f" % body_px)


func _verify_priority() -> void:
	var renderer := Highframe.new()
	var context := {
		"boss_defeat_active": true,
		"boss_victory_active": true,
		"active_item_boss_stun_active": true,
		"boss_dash_active": true,
		"stage1_pododaejang_arrest_rope_active": true,
		"stage1_pododaejang_arrest_rope_throw_progress": 0.3,
		"stage1_pododaejang_arrest_rope_bound_visual_active": true,
		"boss_patrol_guards_summon_active": true,
		"boss_patrol_guards_summon_progress": 0.5,
		"boss_hit_active": true,
		"boss_is_walking": true,
	}
	_expect(_key(renderer, context) == "defeat", "defeat should outrank every pose")
	context["boss_defeat_active"] = false
	_expect(_key(renderer, context) == "victory", "victory should outrank stun, dash, skills, contact and walk")
	context["boss_victory_active"] = false
	_expect(_key(renderer, context) == "stun", "stun should outrank dash and the skills")
	context["active_item_boss_stun_active"] = false
	_expect(_key(renderer, context) == "dash_right", "a dash should outrank the rope and the summon")
	context["boss_dash_active"] = false
	_expect(_key(renderer, context) == "rope_throw", "the rope throw should outrank the haul, the summon and contact")
	context["stage1_pododaejang_arrest_rope_active"] = false
	_expect(_key(renderer, context) == "rope_haul", "hauling the bound target should outrank the summon and contact")
	context["stage1_pododaejang_arrest_rope_bound_visual_active"] = false
	_expect(_key(renderer, context) == "summon", "the guard summon should outrank contact")
	context["boss_patrol_guards_summon_active"] = false
	_expect(_key(renderer, context) == "hit", "ball contact should outrank walk")
	context["boss_hit_active"] = false
	_expect(_key(renderer, context) == "walk", "walking should use the frontal walk")
	context["boss_is_walking"] = false
	_expect(_key(renderer, context) == "idle", "idle should be the final fallback")
	for source in ["status_boss_stun_active", "ragnarok_hammer_boss_stun_active", "boss_electric_stun_active", "boss_whip_post_stun_active"]:
		_expect(_key(renderer, {source: true, "stage1_pododaejang_arrest_rope_active": true}) == "stun", "%s should stun him" % source)
	_expect(_key(renderer, {"boss_dash_active": true, "boss_dash_direction": -1}) == "dash_left", "a left dash should use the left sheet")
	_expect(_key(renderer, {"boss_arrest_rope_active": true}) == "rope_throw", "the shared rope key should also start the throw")


func _skill_context() -> Dictionary:
	return {
		"current_stage": 1,
		"stage1_boss_variant": "podo",
		"boss_pos": Vector2(330.0, 135.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_hitbox_height": 40.0,
		"boss_sprite_draw_size": Highframe.DRAW_SIZE,
		"boss_visual_center_y_offset": Highframe.VISUAL_CENTER_Y_OFFSET,
		"player_pos": Vector2(310.0, 650.0),
		"player_paddle_size": Vector2(140.0, 42.0),
		"width": 760.0,
		"height": 750.0,
	}


# 포승줄: 실제 상태의 0.7초 던지기(42프레임)가 줄을 감아 돌리고 던지는 칸을 지나 해제 칸(당기는 자세)에 닿고,
# 그때부터 그려진 줄이 주먹에서 나가 끝날 때 대상에 닿는다. 묶이면 당기는 반복을 돈다.
func _verify_rope_throw_and_haul() -> void:
	var renderer := Highframe.new()
	var release := int(Highframe.ROPE_THROW_RELEASE_CELL)
	var state := ArrestRopeState.new()
	var context := _skill_context()
	_expect(state.activate_for_test(context), "the arrest rope should start in a Pododaejang battle")
	var draw: Dictionary = state.get_draw_context()
	_expect(_key(renderer, draw) == "rope_throw" and _frame(renderer, draw) == 0, "a fresh throw should start on the throw clip's first cell")
	_expect(is_zero_approx(float(draw.get("stage1_pododaejang_arrest_rope_flight_progress", -1.0))), "the drawn rope should still be in his hands as the throw starts")
	state.update(ArrestRopeState.THROWING_FRAMES * 0.3, context)
	draw = state.get_draw_context()
	var mid := _frame(renderer, draw)
	_expect(mid > 0 and mid < release, "the whirl should run inside the throw cells, got %d" % mid)
	_expect(is_zero_approx(float(draw.get("stage1_pododaejang_arrest_rope_flight_progress", -1.0))), "the drawn rope should not fly while the sheet whirls it")
	state.update(ArrestRopeState.THROWING_FRAMES * (ArrestRopeState.ROPE_RELEASE_PROGRESS - 0.3) - 0.5, context)
	draw = state.get_draw_context()
	_expect(_frame(renderer, draw) == release - 1, "the fling should end just before the release")
	state.update(1.0, context)
	draw = state.get_draw_context()
	var flight := float(draw.get("stage1_pododaejang_arrest_rope_flight_progress", -1.0))
	_expect(_frame(renderer, draw) == release and flight > 0.0 and flight < 0.2, "past the release the haul stance should hold while the rope leaves his fists, got cell %d flight %.3f" % [_frame(renderer, draw), flight])
	# 줄이 나가는 자리 = 해제 칸에 그려진 주먹(옛 출발점 패들 아래 가운데는 그려진 몸 위였다).
	var origin: Vector2 = draw.get("stage1_pododaejang_arrest_rope_origin", Vector2.ZERO)
	var fists := Highframe.rope_hand_point(context)
	_expect(origin.distance_to(fists) < 1.0, "the rope should start from his drawn fists (%s vs %s)" % [str(origin), str(fists)])
	var paddle_bottom := float((context["boss_pos"] as Vector2).y) + float(context["boss_hitbox_height"])
	_expect(origin.y > paddle_bottom + 30.0, "the fists hang well below the paddle line, not on it")
	state.update(ArrestRopeState.THROWING_FRAMES, context)
	draw = state.get_draw_context()
	_expect(str(draw.get("stage1_pododaejang_arrest_rope_phase", "")) == "bound" and _key(renderer, draw) == "rope_haul", "a caught player should be hauled on the haul loop")
	var hauling := Highframe.new()
	hauling.call("_update_motion_state", 0.016, 100.0, draw)
	var first := _frame(hauling, draw)
	hauling.call("_update_motion_state", Highframe.ROPE_HAUL_CYCLE_SEC * 0.4, 100.0, draw)
	_expect(_frame(hauling, draw) != first and _frame(hauling, draw) == int(floor((0.016 + Highframe.ROPE_HAUL_CYCLE_SEC * 0.4) / Highframe.ROPE_HAUL_CYCLE_SEC * _count("rope_haul"))), "the haul should heave on its own loop clock")
	hauling.call("_update_motion_state", 0.016, 100.0, {})
	_expect(is_zero_approx(float(hauling.get("_haul_time"))), "the haul clock should restart once the bind ends")
	# 그려진 줄: 해제 전에는 그리지 않고, 해제 뒤 비행 진행도로 늘어난다.
	var skill_source := FileAccess.get_file_as_string(SKILL_RENDERER_PATH)
	_expect(skill_source.contains("\"stage1_pododaejang_arrest_rope_flight_progress\"") and skill_source.contains("if progress <= 0.0:\n\t\t\treturn"), "the drawn rope should wait for the release and fly by the flight progress")
	_expect(FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_pododaejang_arrest_rope_skill_state.gd").contains("+ ROPE_HAND_OFFSET"), "the rope state should start the rope from its hand offset")


# 포졸 부르기: 실제 상태의 1초 부르기(60프레임) 진행도로 칸이 간다.
func _verify_summon() -> void:
	var renderer := Highframe.new()
	var state := PatrolGuardsState.new()
	state.set_rng_seed_for_test(7)
	var context := _skill_context()
	_expect(state.activate(context), "the guard summon should start in a Pododaejang battle")
	var draw: Dictionary = state.get_draw_context()
	_expect(_key(renderer, draw) == "summon" and _frame(renderer, draw) == 0, "the call should start on its first cell")
	state.update_and_collide(PatrolGuardsState.SUMMON_MOTION_FRAMES * 0.5, {}, context)
	draw = state.get_draw_context()
	var mid := _frame(renderer, draw)
	_expect(mid == int(floor(0.5 * _count("summon"))), "half the call should sit on the middle cell, got %d" % mid)
	state.update_and_collide(PatrolGuardsState.SUMMON_MOTION_FRAMES * 0.5, {}, context)
	draw = state.get_draw_context()
	_expect(not bool(draw.get("boss_patrol_guards_summon_active", true)) and _key(renderer, draw) != "summon", "the call should end when the guards start patrolling")


func _verify_hit_and_dash() -> void:
	var renderer := Highframe.new()
	var hit_count := _count("hit")
	_expect(_frame(renderer, {"boss_hit_active": true, "boss_hit_progress": 0.0}) == 0, "contact should begin on its first cell")
	_expect(_frame(renderer, {"boss_hit_active": true, "boss_hit_progress": 0.999}) == hit_count - 1, "contact should play to its last cell")
	_expect(_frame(renderer, {"boss_hit_active": true, "boss_hit_frame": 4}) == int(floor(0.5 * hit_count)), "the shared hit step should map onto the cells")
	for key in ["dash_left", "dash_right"]:
		var direction := -1 if key == "dash_left" else 1
		var segments: Vector2i = Highframe.DASH_SEGMENT_CELLS[key]
		var count := _count(key)
		_expect(segments.x > 0 and segments.y > segments.x and segments.y < count, "%s segments should split lean, slide and stand-up" % key)
		_expect(_frame(renderer, {"boss_dash_active": true, "boss_dash_direction": direction, "boss_dash_progress": 0.0}) == 0, "%s should start leaning in" % key)
		var slide := _frame(renderer, {"boss_dash_active": true, "boss_dash_direction": direction, "boss_dash_progress": 0.5})
		_expect(slide >= segments.x and slide < segments.y, "%s mid-dash should hold the slide cells" % key)
		_expect(_frame(renderer, {"boss_dash_active": true, "boss_dash_direction": direction, "boss_dash_progress": 0.999}) == count - 1, "%s should end standing back up" % key)


func _verify_loops_and_turn() -> void:
	var renderer := Highframe.new()
	var idle_count := _count("idle")
	renderer.set("_idle_time", Highframe.IDLE_CYCLE_SEC * 0.37)
	var idle_mid := _frame(renderer, {})
	_expect(idle_mid == int(floor(0.37 * idle_count)) and idle_mid > 0, "idle should advance by its loop clock")
	renderer.set("_idle_time", Highframe.IDLE_CYCLE_SEC * 1.37)
	_expect(_frame(renderer, {}) == idle_mid, "idle should loop every cycle")
	renderer.set("_idle_time", 0.0)
	renderer.set("_textures", {"turn": PlaceholderTexture2D.new()})
	renderer.call("_update_motion_state", 0.016, 100.0, {})
	renderer.call("_update_motion_state", 0.016, 102.0, {})
	_expect(not bool(renderer.get("_turn_active")), "moving the way he faces should not spin")
	renderer.call("_update_motion_state", 0.04, 99.0, {})
	renderer.call("_update_motion_state", 0.03, 102.0, {})
	_expect(not bool(renderer.get("_turn_active")), "a reversal shorter than the hold should not spin")
	renderer.call("_update_motion_state", 0.05, 99.0, {})
	renderer.call("_update_motion_state", 0.05, 96.0, {})
	_expect(bool(renderer.get("_turn_active")) and int(renderer.get("_facing")) == -1, "a held reversal should spin to the new side")
	_expect(_key(renderer, {"boss_is_walking": true}) == "turn", "the spin should outrank walk")
	for _i in range(int(ceil(Highframe.TURN_DURATION_SEC / 0.05)) + 1):
		renderer.call("_update_motion_state", 0.05, 96.0, {})
	_expect(not bool(renderer.get("_turn_active")), "the spin should end after its duration")
	for busy in [{"stage1_pododaejang_arrest_rope_active": true}, {"stage1_pododaejang_arrest_rope_bound_visual_active": true}, {"boss_patrol_guards_summon_active": true}]:
		renderer.call("reset")
		renderer.call("_update_motion_state", 0.016, 100.0, {})
		renderer.call("_update_motion_state", 0.05, 97.0, busy)
		renderer.call("_update_motion_state", 0.05, 94.0, busy)
		_expect(not bool(renderer.get("_turn_active")) and int(renderer.get("_facing")) == -1, "a reversal hidden by %s should re-face without a late spin" % str(busy.keys()[0]))


func _verify_results() -> void:
	var renderer := Highframe.new()
	var delay := Highframe.MATCH_DEFEAT_SLUMP_DELAY_SEC
	var scoreboard_constants: Dictionary = (load("res://scripts/hud/scoreboard_state.gd") as GDScript).get_script_constant_map()
	_expect(is_equal_approx(delay, float(scoreboard_constants.get("SCOREBOARD_TOTAL_DURATION", -1.0)) + 0.05), "the sit-down should wait until the point's scoreboard has closed")
	var won := {"boss_victory_active": true, "boss_result_elapsed": 0.72}
	_expect(_key(renderer, won) == "victory" and _frame(renderer, won) == int(floor(0.5 * _count("victory"))), "the hop and the beard stroke should follow the result clock over 1.44 s")
	won["boss_result_elapsed"] = 1.5
	_expect(_key(renderer, won) == "victory_loop", "after the reaction he keeps laughing")
	var lost := {"boss_defeat_active": true, "boss_result_elapsed": delay - 0.05}
	_expect(_key(renderer, lost) == "defeat", "a lost point should end standing")
	lost["boss_result_elapsed"] = delay + 0.1
	_expect(_key(renderer, lost) == "defeat_slump", "only the match-end loot phase reaches the sit-down")
	lost["boss_result_elapsed"] = delay + Highframe.SLUMP_ONCE_SEC + 0.1
	_expect(_key(renderer, lost) == "defeat_loop", "after sitting down he sulks on the loop")
	var clocked := Highframe.new()
	var ctx := {"boss_victory_active": true}
	clocked.call("_update_motion_state", 0.016, 100.0, ctx)
	for _i in range(8):
		clocked.call("_update_motion_state", 0.1, 100.0, ctx)
	_expect(absf(float(clocked.get("_result_time")) - 0.8) < 0.0001 and _frame(clocked, ctx) > 0, "without a published clock the renderer's result clock drives the reaction")
	var lost_ctx := {"boss_defeat_active": true}
	clocked.call("_update_motion_state", 0.1, 100.0, lost_ctx)
	_expect(_key(clocked, lost_ctx) == "defeat" and _frame(clocked, lost_ctx) == 0, "a new result restarts the renderer clock")


# 1층 보스 렌더러: podo 변형이면 포도대장 렌더러가 고르고 배치하며, 탑 산적(podo 위 산적 정체성)은 자기 렌더러다.
func _verify_boss_renderer_delegation() -> void:
	var actor := Stage1BossActorRenderer.new()
	var pododaejang: Object = actor.get("pododaejang_highframe_renderer")
	pododaejang.prewarm_assets()
	var context := {"current_stage": 1, "stage1_boss_variant": "podo", "boss_pos": Vector2(330.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0)}
	var selection: Dictionary = actor._select_sheet(context)
	_expect(str(selection.get("anchor", "")) == "pododaejang" and str(selection.get("key", "")) == "idle" and selection.get("texture") is Texture2D, "the podo variant should hand the pose to the chief constable's renderer")
	var before := float(pododaejang.get("time_sec"))
	var bandit := context.duplicate()
	bandit["boss_sprite_identity"] = "sanjeok"
	var bandit_selection: Dictionary = actor._select_sheet(bandit)
	_expect(str(bandit_selection.get("anchor", "")) != "pododaejang", "the tower bandit on the podo variant keeps his own renderer")
	_expect(is_equal_approx(float(pododaejang.get("time_sec")), before), "bandit draws should not advance the chief constable's clocks")
	var source := FileAccess.get_file_as_string(BOSS_RENDERER_PATH)
	_expect(source.contains("var pododaejang_placed: Dictionary = pododaejang_highframe_renderer.place(boss_visual_rect.get_center(), boss_draw_size)"), "the boss renderer should place the chief constable's cell from his renderer")
	_expect(not source.contains("PODODAEJANG_CELL_SIZE") and not source.contains("_pododaejang_static_selection"), "the retired 3x3 Pododaejang grid path should be gone")
	# 실제 draw(): 트리에 붙은 CanvasItem 의 _draw() 안에서 포도대장 분기(place 배치·그림자·몸 사각형)가 오류 없이 돈다.
	var probe := DrawProbe.new()
	probe.actor = actor
	probe.context = context.duplicate()
	probe.context["boss_hitbox_height"] = 40.0
	probe.context["boss_sprite_draw_size"] = Highframe.DRAW_SIZE
	probe.context["boss_visual_center_y_offset"] = Highframe.VISUAL_CENTER_Y_OFFSET
	root.add_child(probe)
	pododaejang.set("_last_placed", {})
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(probe.drawn > 0, "the production draw should run inside _draw()")
	var visual_center := Vector2(380.0, 25.0 + 20.0 + Highframe.VISUAL_CENTER_Y_OFFSET)
	var expected_cell := Highframe.cell_target_rect(Highframe.feet_from_visual_center(visual_center))
	var placed_rect: Rect2 = (pododaejang.call("get_debug_last_placed") as Dictionary).get("sprite_rect", Rect2())
	_expect(placed_rect.is_equal_approx(expected_cell), "the production draw should place the cell through the chief constable's renderer, got %s" % str(placed_rect))
	probe.queue_free()
	await process_frame


# 승리 하이라이트: 걷기는 선언 격자와 같은 발·칸으로 다시 그린다.
func _verify_highlight_walk() -> void:
	var walk_texture := ProjectResourceLoader.get_cached_texture(str(Highframe.POSE_PATHS["walk"]))
	var context := {
		"current_stage": 1, "stage1_boss_variant": "podo",
		"boss_is_walking": true, "boss_walk_right_sheet": walk_texture, "boss_walk_left_sheet": walk_texture,
		"boss_sprite_frame": 8, "boss_walk_frame_count": 16, "boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0), "boss_hitbox_height": 40.0,
		"boss_visual_center_y_offset": Highframe.VISUAL_CENTER_Y_OFFSET,
		"boss_sprite_draw_size": Highframe.DRAW_SIZE,
	}
	var slot := {}
	HighlightResolver.resolve_into(context, slot)
	var grid: Vector3i = Highframe.MOTION_GRIDS["walk"]
	var frame := int(floor(8.0 * float(grid.z) / 16.0))
	@warning_ignore("integer_division")
	var expected_src := Rect2(float(frame % grid.x) * 320.0, float(frame / grid.x) * 320.0, 320.0, 320.0)
	_expect(walk_texture != null and slot.get("boss_texture") == walk_texture, "the replay should draw his walk sheet")
	_expect((slot.get("boss_src", Rect2()) as Rect2).is_equal_approx(expected_src), "the replay should cut the declared walk cell, got %s" % str(slot.get("boss_src")))
	var visual_center := Vector2(380.0, 25.0 + 20.0 + Highframe.VISUAL_CENTER_Y_OFFSET)
	var expected_dest := Highframe.cell_target_rect(Highframe.feet_from_visual_center(visual_center, 1.0), 1.0)
	_expect((slot.get("boss_dest", Rect2()) as Rect2).is_equal_approx(expected_dest), "the replay should place the cell on the battle feet line")
	context["boss_hit_active"] = true
	slot = {}
	HighlightResolver.resolve_into(context, slot)
	_expect(slot.get("boss_texture") == null, "non-walk poses stay silhouettes in the replay")


func _verify_no_load_in_draw() -> void:
	var path := str(Highframe.POSE_PATHS["idle"])
	ProjectResourceLoader.evict_cached_texture(path)
	var cold := Highframe.new()
	_expect(cold.select({}, 300.0).is_empty(), "a sheet that is not resident should not be drawn")
	_expect(ProjectResourceLoader.get_cached_texture(path) == null, "draw should never load a sheet")
	ProjectResourceLoader.load_imported_texture(path)
	_expect(not cold.select({}, 300.0).is_empty(), "a resident sheet should be picked up without a reload")


func _verify_source_contracts() -> void:
	var source := FileAccess.get_file_as_string(RENDERER_PATH)
	_expect(not source.contains("ProjectResourceLoader.load_texture("), "sheets should load only as imported textures")
	_expect(not source.contains("flip_h"), "the frontal set must not mirror at runtime")
	_expect(not source.contains("stage1_pododaejang_arrest_rope_skill_state.gd") and not source.contains("stage1_pododaejang_patrol_guards_skill_state.gd"), "the renderer reads the skills' published progress, not their states (the replay resolver preloads it)")


func _count(key: String) -> int:
	var grid: Vector3i = EXPECTED_GRIDS.get(key, Vector3i(1, 1, 1))
	return maxi(1, grid.z)


func _total_cells() -> int:
	var total := 0
	for key in EXPECTED_GRIDS:
		total += (EXPECTED_GRIDS[key] as Vector3i).z
	return total


func _key(renderer: Object, context: Dictionary) -> String:
	return str(renderer.get_debug_selected_pose(context).get("key", ""))


func _frame(renderer: Object, context: Dictionary) -> int:
	return int(renderer.get_debug_selected_pose(context).get("frame", -1))


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
