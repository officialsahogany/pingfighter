extends SceneTree

# 탑 산적(1층 podo 변형, 조우 sanjeok) 찡그린 투박이 치비 고프레임 렌더러 계약 씰
# (2026-10-06, docs/sprites/tower_sanjeok.md). 실제 산적 상태(방망이강타·화약탄)의 그리기 키,
# 선택 우선순위·시계, 발선 배치, 1층 보스 렌더러 위임, 승리 하이라이트 걷기를 본다.

const Art := preload("res://scripts/tower_ascent/tower_sanjeok_combat_art.gd")
const Highframe := preload("res://scripts/tower_ascent/tower_sanjeok_highframe_renderer.gd")
const CombatState := preload("res://scripts/tower_ascent/tower_sanjeok_combat_state.gd")
const BombState := preload("res://scripts/tower_ascent/tower_sanjeok_bomb_state.gd")
const ClubFxHost := preload("res://scripts/tower_ascent/tower_sanjeok_club_fx_host.gd")
const Stage1BossActorRenderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const HighlightResolver := preload("res://scripts/core/victory_highlight_actor_resolver.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

# (columns, rows, frames) from
# docs/art_candidates/sanjeok_chibi_highframe_20261006/sanjeok_chibi_highframe_runtime_manifest_v1.json.
const EXPECTED_GRIDS := {
	"idle": Vector3i(5, 7, 35),
	"walk": Vector3i(4, 6, 24),
	"hit": Vector3i(4, 5, 20),
	"club_ready": Vector3i(3, 4, 12),
	"club_charge": Vector3i(5, 8, 39),
	"club_swing": Vector3i(4, 5, 19),
	"bomb_throw": Vector3i(4, 6, 23),
	"dash_left": Vector3i(4, 5, 20),
	"dash_right": Vector3i(5, 7, 34),
	"turn": Vector3i(3, 5, 15),
	"stun": Vector3i(5, 8, 37),
	"victory": Vector3i(5, 7, 33),
	"victory_loop": Vector3i(5, 9, 45),
	"defeat": Vector3i(5, 8, 37),
	"defeat_slump": Vector3i(4, 6, 24),
	"defeat_loop": Vector3i(6, 6, 36),
}
const MANIFEST_ANCHOR := Vector2(150.417, 269.583)
const RENDERER_PATH := "res://scripts/tower_ascent/tower_sanjeok_highframe_renderer.gd"
const BOSS_RENDERER_PATH := "res://scripts/stages/stage1/stage1_boss_actor_renderer.gd"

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
	_verify_club_strike()
	_verify_powder_bomb()
	_verify_hit_and_dash()
	_verify_loops_and_turn()
	_verify_results()
	await _verify_boss_renderer_delegation()
	_verify_highlight_walk()
	_verify_no_load_in_draw()
	_verify_source_contracts()
	if _failures.is_empty():
		print("tower_sanjeok_highframe_sprite_smoke: ok poses=%d cells=%d" % [EXPECTED_GRIDS.size(), _total_cells()])
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_paths_and_grids() -> void:
	_expect(EXPECTED_GRIDS.size() == 16, "the expected table should list sixteen poses")
	_expect(Art.POSE_KEYS.size() == EXPECTED_GRIDS.size() and Highframe.POSE_KEYS == Art.POSE_KEYS, "the renderer should walk the art module's pose order")
	for key_value in EXPECTED_GRIDS:
		var key := str(key_value)
		var grid: Vector3i = EXPECTED_GRIDS[key]
		_expect(Highframe.MOTION_GRIDS.get(key, Vector3i.ZERO) == grid, "%s grid should match the pack manifest" % key)
		var path := str(Art.PATHS.get(key, ""))
		_expect(path.ends_with("sanjeok_%s_chibi_hf_v1_%dx%d.png" % [key, grid.x, grid.y]), "%s should use its v1 high-frame path, got %s" % [key, path])
		_expect(FileAccess.file_exists(path) and FileAccess.file_exists(path + ".import"), "%s sheet and its import settings should exist" % key)
	_expect(Highframe.SOURCE_GROUND_ANCHOR.distance_to(MANIFEST_ANCHOR) < 0.01, "the feet anchor should be the manifest's runtime ground anchor")
	_expect(is_equal_approx(Highframe.SOURCE_CELL_SIZE, 320.0), "cells are the 768px camera at 320px")
	# 방망이강타 준비 시간은 상태의 PREPARE_LEAD_FRAMES 와 같다(렌더러는 상태를 preload 하지 않아 리터럴로 둔다).
	_expect(is_equal_approx(Highframe.CLUB_READY_SEC, CombatState.PREPARE_LEAD_FRAMES / 60.0), "the club ready clip should span the state's prepare lead")
	# 옛 7장(8~16칸) 경로는 사라졌다.
	for state in ["attack", "dash"]:
		_expect(not Art.PATHS.has(state), "the retired %s sheet key should be gone" % state)


func _verify_staged_prewarm() -> void:
	var renderer := Highframe.new()
	var textures: Dictionary = renderer.get("_textures")
	for step in range(Art.POSE_KEYS.size()):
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


# 발선: 옛 시트와 기합 게이지가 쓰는 몸 중심 아래 0.348 x 152px. 한 배율·한 발 앵커, 축소는 칸·발 거리를 함께 줄인다.
func _verify_geometry() -> void:
	var renderer := Highframe.new()
	_expect(is_equal_approx(Highframe.FOOT_BELOW_CENTER, ClubFxHost.GAUGE_FEET_Y_RATIO * ClubFxHost.BOSS_DRAW_SIZE.y), "the feet should stay on the club gauge's feet line")
	var center := Vector2(400.0, 90.0)
	var placed: Dictionary = renderer.place(center, Art.DRAW_SIZE)
	var rect: Rect2 = placed["sprite_rect"]
	var scale := Highframe.CELL_DRAW_SIZE / Highframe.SOURCE_CELL_SIZE
	var feet := rect.position + Highframe.SOURCE_GROUND_ANCHOR * scale
	_expect(feet.distance_to(center + Vector2(0.0, Highframe.FOOT_BELOW_CENTER)) < 0.01, "the anchor feet should land on the feet line, got %s" % str(feet))
	_expect(rect.size.is_equal_approx(Vector2(Highframe.CELL_DRAW_SIZE, Highframe.CELL_DRAW_SIZE)), "every cell draws at one size")
	var body: Rect2 = placed["body_rect"]
	_expect(is_equal_approx(body.get_center().x, center.x) and is_equal_approx(body.end.y, feet.y + Highframe.BODY_RECT_SIZE.y - Highframe.BODY_RECT_TOP_ABOVE_FEET), "the shadow/status body rect should stand on the feet")
	var star: Vector2 = placed["stun_star_center"]
	_expect(rect.has_point(star) and star.y < feet.y - 80.0, "stun stars should orbit the drawn head")
	var small: Dictionary = renderer.place(center, Art.DRAW_SIZE * 0.5)
	var small_rect: Rect2 = small["sprite_rect"]
	var small_feet := small_rect.position + Highframe.SOURCE_GROUND_ANCHOR * scale * 0.5
	_expect(small_rect.size.is_equal_approx(rect.size * 0.5) and small_feet.distance_to(center + Vector2(0.0, Highframe.FOOT_BELOW_CENTER * 0.5)) < 0.01, "the boss shrink should scale the cell and the feet offset together")
	# 기준 자세(정지 0번 칸, 기록부 알파 상자) 몸 키: 보스 기준 86~96px(옛 산적 시트 97~102px).
	var idle_box: Array = [67, 60, 243, 269]
	var body_px := (float(idle_box[3]) - float(idle_box[1])) * scale
	_expect(body_px >= 86.0 and body_px <= 96.0, "the anchor body should sit in the boss standard's 86-96 game px, got %.1f" % body_px)


func _verify_priority() -> void:
	var renderer := Highframe.new()
	var context := {
		"boss_defeat_active": true,
		"boss_victory_active": true,
		"active_item_boss_stun_active": true,
		"sanjeok_club_holding": true,
		"sanjeok_bomb_windup": {"active": true, "progress": 0.5},
		"boss_dash_active": true,
		"boss_hit_active": true,
		"boss_is_walking": true,
	}
	_expect(_key(renderer, context) == "defeat", "defeat should outrank every pose")
	context["boss_defeat_active"] = false
	_expect(_key(renderer, context) == "victory", "victory should outrank stun, skills, dash, contact and walk")
	context["boss_victory_active"] = false
	_expect(_key(renderer, context) == "stun", "stun should outrank the skills")
	context["active_item_boss_stun_active"] = false
	_expect(_key(renderer, context) == "club_charge", "the held club strike should outrank the bomb, dash and contact")
	context["sanjeok_club_holding"] = false
	_expect(_key(renderer, context) == "bomb_throw", "the bomb windup should outrank dash and contact")
	context["sanjeok_bomb_windup"] = {"active": false, "progress": 0.0}
	_expect(_key(renderer, context) == "dash_right", "a dash should outrank contact")
	context["boss_dash_active"] = false
	_expect(_key(renderer, context) == "hit", "ball contact should outrank walk")
	context["boss_hit_active"] = false
	_expect(_key(renderer, context) == "walk", "walking should use the frontal walk")
	context["boss_is_walking"] = false
	_expect(_key(renderer, context) == "idle", "idle should be the final fallback")
	for source in ["status_boss_stun_active", "ragnarok_hammer_boss_stun_active", "boss_electric_stun_active", "boss_whip_post_stun_active"]:
		_expect(_key(renderer, {source: true, "sanjeok_club_holding": true}) == "stun", "%s should stun him" % source)
	_expect(_key(renderer, {"boss_dash_active": true, "boss_dash_direction": -1}) == "dash_left", "a left dash should use the left sheet")


# 방망이강타: 실제 상태의 준비(공이 30프레임 안) → 잡고 응축(0.7~2초) → 마지막 0.1초 휘두름 → 회복 0.5초.
func _verify_club_strike() -> void:
	var renderer := Highframe.new()
	var contact_cell := int(Highframe.CLUB_SWING_CONTACT_CELL)
	var swing_count := _count("club_swing")
	_expect(contact_cell > 0 and contact_cell < swing_count - 1, "the swing sheet should split the whip-round and the follow-through")
	var state := CombatState.new()
	state.cooldown_remaining_frames = 0.0
	var boss_pos := Vector2(330.0, 25.0)
	var approach := {"current_stage": 1, "ball_active": true, "ball_pos": Vector2(380.0, 90.0), "ball_vel": Vector2(0.0, -6.0), "boss_pos": boss_pos}
	state.update(1.0, approach)
	var draw: Dictionary = state.get_draw_context()
	_expect(bool(draw.get("sanjeok_club_preparing", false)), "the state should prepare when the ball closes in")
	_expect(_key(renderer, draw) == "club_ready" and _frame(renderer, draw) == 0, "preparing should start the club-ready clip")
	renderer.set("_ready_time", Highframe.CLUB_READY_SEC * 0.999)
	_expect(_frame(renderer, draw) == _count("club_ready") - 1, "the ready clip should end in the batting stance")
	renderer.set("_ready_time", 0.0)
	# 준비·응축 시계는 실제 움직임 갱신이 돌리고, 그 상태가 끝나면 0 으로 돌아간다.
	var clocked := Highframe.new()
	clocked.call("_update_motion_state", 0.1, 100.0, {"sanjeok_club_preparing": true})
	clocked.call("_update_motion_state", 0.2, 100.0, {"sanjeok_club_preparing": true})
	_expect(is_equal_approx(float(clocked.get("_ready_time")), 0.3), "the club-ready clock should run while the ball closes in")
	clocked.call("_update_motion_state", 0.25, 100.0, {"sanjeok_club_holding": true})
	_expect(is_equal_approx(float(clocked.get("_ready_time")), 0.0) and is_equal_approx(float(clocked.get("_charge_time")), 0.25), "the charge clock should take over once the ball is held")
	clocked.call("_update_motion_state", 0.1, 100.0, {})
	_expect(is_equal_approx(float(clocked.get("_charge_time")), 0.0), "the charge clock should restart after the hold")
	state.register_boss_hit(Vector2(0.0, -6.0), {"ball_pos": Vector2(380.0, 79.0), "boss_pos": boss_pos}, {}, 6.0, 8.0)
	state.charge_total_frames = 120.0
	state.charge_remaining_frames = 120.0
	draw = state.get_draw_context()
	_expect(is_equal_approx(float(draw.get("sanjeok_club_swing_progress", 0.0)), -1.0) and is_equal_approx(float(draw.get("sanjeok_club_recovery_progress", 0.0)), -1.0), "a fresh hold publishes no swing or recovery clock")
	_expect(_key(renderer, draw) == "club_charge", "holding the ball should strain in the batting stance")
	renderer.set("_charge_time", Highframe.CLUB_CHARGE_CYCLE_SEC * 0.5)
	var charge_mid := _frame(renderer, draw)
	renderer.set("_charge_time", Highframe.CLUB_CHARGE_CYCLE_SEC * 1.5)
	_expect(charge_mid > 0 and _frame(renderer, draw) == charge_mid, "the charge loop should follow its own clock and repeat")
	state.advance_ball_hold(115.0, {}, {}, {})
	draw = state.get_draw_context()
	_expect(bool(draw.get("sanjeok_club_swinging", false)) and float(draw.get("sanjeok_club_swing_progress", -1.0)) > 0.0, "the last 0.1 s should publish the swing clock")
	var whip := _frame(renderer, draw)
	_expect(_key(renderer, draw) == "club_swing" and whip >= 0 and whip < contact_cell, "the swing lead should whip the club round before contact")
	state.advance_ball_hold(10.0, {}, {}, {})
	draw = state.get_draw_context()
	_expect(is_equal_approx(float(draw.get("sanjeok_club_recovery_progress", -1.0)), 0.0), "the release tick should start the recovery clock")
	_expect(_key(renderer, draw) == "club_swing" and _frame(renderer, draw) == contact_cell, "contact should hold the impact cell through the hitstop")
	var previous := contact_cell
	for tick in range(29):
		state.update(1.0, {"current_stage": 1, "ball_active": true, "ball_pos": Vector2(380.0, 300.0), "ball_vel": Vector2(0.0, 9.0), "boss_pos": boss_pos})
		draw = state.get_draw_context()
		var cell := _frame(renderer, draw)
		_expect(cell >= previous, "the follow-through should only move forward (tick %d)" % tick)
		previous = cell
	_expect(previous >= swing_count - 2, "the recovery should end with the club back on the shoulder, got %d" % previous)
	state.update(1.0, {"current_stage": 1, "ball_active": true, "ball_pos": Vector2(380.0, 320.0), "ball_vel": Vector2(0.0, 9.0), "boss_pos": boss_pos})
	draw = state.get_draw_context()
	_expect(float(draw.get("sanjeok_club_recovery_progress", 0.0)) < 0.0 and _key(renderer, draw) != "club_swing", "after recovery the club pose should end")


# 화약탄: 준비 0.6초는 손이 올라가 젖혀지고, 던지는 24프레임에 팔이 내리꽂힌다.
func _verify_powder_bomb() -> void:
	var renderer := Highframe.new()
	var release := int(Highframe.BOMB_RELEASE_CELL)
	var count := _count("bomb_throw")
	_expect(release > 0 and release < count - 1, "the throw sheet should split the windup and the throw")
	var bomb := BombState.new()
	bomb.windup_remaining_frames = BombState.WINDUP_FRAMES
	var draw: Dictionary = bomb.get_draw_context()
	_expect(_key(renderer, draw) == "bomb_throw" and _frame(renderer, draw) == 0, "the windup should start the throw clip")
	bomb.windup_remaining_frames = 1.0
	draw = bomb.get_draw_context()
	_expect(_frame(renderer, draw) == release - 1, "the windup should end cocked back")
	bomb.windup_remaining_frames = 0.0
	bomb.throw_remaining_frames = BombState.THROW_POSE_FRAMES
	draw = bomb.get_draw_context()
	_expect(is_equal_approx(float(draw.get("sanjeok_bomb_throw_progress", -1.0)), 0.0) and _frame(renderer, draw) == release, "the release should start the throw from the cocked cell")
	bomb.throw_remaining_frames = 0.5
	draw = bomb.get_draw_context()
	_expect(_frame(renderer, draw) == count - 1, "the throw should end on its last cell")
	bomb.throw_remaining_frames = 0.0
	draw = bomb.get_draw_context()
	_expect(float(draw.get("sanjeok_bomb_throw_progress", 0.0)) < 0.0 and _key(renderer, draw) == "idle", "no throw pose after the throw frames")
	# 던지는 폭탄의 출발점(상태)은 그려진 마지막 준비 칸의 젖힌 주먹과 같다(그리는 폭탄이 놓일 때 튀지 않는다).
	var hand_context := {"boss_pos": Vector2(330.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0), "boss_paddle_width": 100.0, "boss_hitbox_height": 40.0,
		"boss_sprite_draw_size": Art.DRAW_SIZE, "boss_visual_center_y_offset": 30.0, "sanjeok_bomb_windup": {"active": true, "progress": 0.999}}
	var drawn_fist := Highframe.bomb_hand_point(hand_context)
	var release_point: Vector2 = bomb.call("_hand_position", hand_context)
	_expect(drawn_fist.distance_to(release_point) < 1.0, "the thrown bomb should start from the drawn cocked fist (%s vs %s)" % [str(release_point), str(drawn_fist)])
	hand_context["sanjeok_bomb_windup"] = {"active": true, "progress": 0.0}
	_expect(Highframe.bomb_hand_point(hand_context).y > drawn_fist.y + 40.0, "the held bomb should start low in the resting fist and rise with the hand")
	_expect(Highframe.BOMB_HAND_POINTS.size() == release, "every windup cell should declare its fist point")
	_expect(FileAccess.get_file_as_string("res://scripts/tower_ascent/tower_sanjeok_bomb_fx_host.gd").contains("layer.hand = Highframe.bomb_hand_point(context)"), "the bomb FX host should draw the held bomb on the drawn fist")
	# 공유 boss_hit_* 덮어쓰기(1→3)는 그대로다(기존 씰과 옛 렌더러 경로).
	var combat := CombatState.new()
	combat.bomb_state.throw_remaining_frames = BombState.THROW_POSE_FRAMES
	_expect(int(combat.get_draw_context().get("boss_hit_frame", -1)) == 1, "the shared throw frames should still start at 1")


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
		_expect(segments.x > 0 and segments.y > segments.x and segments.y < count, "%s segments should split lean, lunge and stand-up" % key)
		_expect(_frame(renderer, {"boss_dash_active": true, "boss_dash_direction": direction, "boss_dash_progress": 0.0}) == 0, "%s should start leaning in" % key)
		var lunge := _frame(renderer, {"boss_dash_active": true, "boss_dash_direction": direction, "boss_dash_progress": 0.5})
		_expect(lunge >= segments.x and lunge < segments.y, "%s mid-dash should hold the lunge cells" % key)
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
	_expect(not bool(renderer.get("_turn_active")), "moving the way he faces should not twirl")
	renderer.call("_update_motion_state", 0.04, 99.0, {})
	renderer.call("_update_motion_state", 0.03, 102.0, {})
	_expect(not bool(renderer.get("_turn_active")), "a reversal shorter than the hold should not twirl")
	renderer.call("_update_motion_state", 0.05, 99.0, {})
	renderer.call("_update_motion_state", 0.05, 96.0, {})
	_expect(bool(renderer.get("_turn_active")) and int(renderer.get("_facing")) == -1, "a held reversal should twirl to the new side")
	_expect(_key(renderer, {"boss_is_walking": true}) == "turn", "the twirl should outrank walk")
	for _i in range(int(ceil(Highframe.TURN_DURATION_SEC / 0.05)) + 1):
		renderer.call("_update_motion_state", 0.05, 96.0, {})
	_expect(not bool(renderer.get("_turn_active")), "the twirl should end after its duration")
	renderer.call("reset")
	renderer.call("_update_motion_state", 0.016, 100.0, {})
	var holding := {"sanjeok_club_holding": true}
	renderer.call("_update_motion_state", 0.05, 97.0, holding)
	renderer.call("_update_motion_state", 0.05, 94.0, holding)
	_expect(not bool(renderer.get("_turn_active")) and int(renderer.get("_facing")) == -1, "a reversal hidden by the club strike should re-face without a late twirl")


func _verify_results() -> void:
	var renderer := Highframe.new()
	var delay := Highframe.MATCH_DEFEAT_SLUMP_DELAY_SEC
	var scoreboard_constants: Dictionary = (load("res://scripts/hud/scoreboard_state.gd") as GDScript).get_script_constant_map()
	_expect(is_equal_approx(delay, float(scoreboard_constants.get("SCOREBOARD_TOTAL_DURATION", -1.0)) + 0.05), "the sit-down should wait until the point's scoreboard has closed")
	var won := {"boss_victory_active": true, "boss_result_elapsed": 0.72}
	_expect(_key(renderer, won) == "victory" and _frame(renderer, won) == int(floor(0.5 * _count("victory"))), "the club thrust should follow the result clock over 1.44 s")
	won["boss_result_elapsed"] = 1.5
	_expect(_key(renderer, won) == "victory_loop", "after the thrust he keeps roaring with laughter")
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


# 1층 보스 렌더러: 정체성이 sanjeok 이면 산적 렌더러가 고르고 배치하며, 없으면 포도대장 격자 그대로다.
func _verify_boss_renderer_delegation() -> void:
	var actor := Stage1BossActorRenderer.new()
	var sanjeok: Object = actor.get("sanjeok_highframe_renderer")
	sanjeok.prewarm_assets()
	var context := {"current_stage": 1, "stage1_boss_variant": "podo", "boss_sprite_identity": "sanjeok", "boss_pos": Vector2(330.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0)}
	var selection: Dictionary = actor._select_sheet(context)
	_expect(str(selection.get("anchor", "")) == "sanjeok" and str(selection.get("key", "")) == "idle" and selection.get("texture") is Texture2D, "the identity should hand the pose to the bandit's renderer")
	var before := float(sanjeok.get("time_sec"))
	var static_texture := ImageTexture.create_from_image(Image.create(768, 768, false, Image.FORMAT_RGBA8))
	var podo := context.duplicate()
	podo.erase("boss_sprite_identity")
	podo["boss_idle_sheet"] = static_texture
	var podo_selection: Dictionary = actor._select_sheet(podo)
	_expect(podo_selection.get("texture") != static_texture and str(podo_selection.get("anchor", "pododaejang")) == "pododaejang", "ordinary Pododaejang draws from his own high-frame renderer (2026-10-08)")
	_expect(is_equal_approx(float(sanjeok.get("time_sec")), before), "Pododaejang draws should not advance the bandit's clocks")
	var source := FileAccess.get_file_as_string(BOSS_RENDERER_PATH)
	_expect(source.contains("var placed: Dictionary = sanjeok_highframe_renderer.place(boss_visual_rect.get_center(), boss_draw_size)"), "the boss renderer should place the bandit's cell from his renderer")
	var select_source := _section(source, "func _select_sheet(", "func _select_pododaejang_sheet(")
	_expect(select_source.find("\"sanjeok\"") >= 0 and select_source.find("\"sanjeok\"") < select_source.find("_is_pododaejang_variant"), "the identity check should come before the podo variant check")
	# 실제 draw(): 트리에 붙은 CanvasItem 의 _draw() 안에서 산적 분기(place 배치·그림자·몸 사각형)가 오류 없이 돈다.
	var probe := DrawProbe.new()
	probe.actor = actor
	probe.context = context.duplicate()
	probe.context["boss_hitbox_height"] = 40.0
	probe.context["boss_sprite_draw_size"] = Art.DRAW_SIZE
	probe.context["boss_visual_center_y_offset"] = 30.0
	root.add_child(probe)
	sanjeok.set("_last_placed", {})
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(probe.drawn > 0, "the production draw should run inside _draw()")
	var visual_center := Vector2(380.0, 25.0 + 20.0 + 30.0)
	var expected_cell := Highframe.cell_target_rect(Highframe.feet_from_visual_center(visual_center))
	var placed_rect: Rect2 = (sanjeok.call("get_debug_last_placed") as Dictionary).get("sprite_rect", Rect2())
	_expect(placed_rect.is_equal_approx(expected_cell), "the production draw should place the cell through the bandit's renderer, got %s" % str(placed_rect))
	probe.queue_free()
	await process_frame


# 승리 하이라이트: 걷기는 선언 격자와 같은 발·칸으로 다시 그린다.
func _verify_highlight_walk() -> void:
	var walk_texture := ProjectResourceLoader.get_cached_texture(str(Art.PATHS["walk"]))
	var context := {
		"current_stage": 1, "stage1_boss_variant": "podo", "boss_sprite_identity": "sanjeok",
		"boss_is_walking": true, "boss_walk_right_sheet": walk_texture, "boss_walk_left_sheet": walk_texture,
		"boss_sprite_frame": 8, "boss_walk_frame_count": 16, "boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0), "boss_hitbox_height": 40.0, "boss_visual_center_y_offset": 30.0,
		"boss_sprite_draw_size": Art.DRAW_SIZE,
	}
	var slot := {}
	HighlightResolver.resolve_into(context, slot)
	var grid: Vector3i = Highframe.MOTION_GRIDS["walk"]
	var frame := int(floor(8.0 * float(grid.z) / 16.0))
	@warning_ignore("integer_division")
	var expected_src := Rect2(float(frame % grid.x) * 320.0, float(frame / grid.x) * 320.0, 320.0, 320.0)
	_expect(walk_texture != null and slot.get("boss_texture") == walk_texture, "the replay should draw his walk sheet")
	_expect((slot.get("boss_src", Rect2()) as Rect2).is_equal_approx(expected_src), "the replay should cut the declared walk cell, got %s" % str(slot.get("boss_src")))
	var visual_center := Vector2(380.0, 25.0 + 20.0 + 30.0)
	var expected_dest := Highframe.cell_target_rect(Highframe.feet_from_visual_center(visual_center, 1.0), 1.0)
	_expect((slot.get("boss_dest", Rect2()) as Rect2).is_equal_approx(expected_dest), "the replay should place the cell on the battle feet line")
	context["boss_hit_active"] = true
	slot = {}
	HighlightResolver.resolve_into(context, slot)
	_expect(slot.get("boss_texture") == null, "non-walk poses stay silhouettes in the replay")


func _verify_no_load_in_draw() -> void:
	var path := str(Art.PATHS["idle"])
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
	_expect(not source.contains("tower_sanjeok_combat_state.gd"), "the renderer should not preload the combat state (the replay resolver preloads it)")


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


func _section(source: String, start_marker: String, end_marker: String) -> String:
	var start_index := source.find(start_marker)
	if start_index < 0:
		return ""
	var end_index := source.find(end_marker, start_index + start_marker.length())
	return source.substr(start_index) if end_index < 0 else source.substr(start_index, end_index - start_index)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
