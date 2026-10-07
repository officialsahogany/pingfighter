extends SceneTree

# 1층 각시탈(변형 gaksi) 칠한 치비 고프레임 렌더러 계약 씰 (2026-10-07, docs/sprites/stage1_gaksital.md).
# 실제 부채 던지기·부채바람 상태의 그리기 키, 선택 우선순위·시계, 발선 배치, 1층 보스 렌더러 위임,
# 승리 하이라이트 걷기, 그리기 중 읽기 금지를 본다.

const Highframe := preload("res://scripts/stages/stage1/stage1_gaksital_highframe_renderer.gd")
const DaljiHighframe := preload("res://scripts/stages/stage1/stage1_dalji_highframe_renderer.gd")
const FanThrowState := preload("res://scripts/stages/stage1/stage1_gaksital_fan_throw_skill_state.gd")
const FanWindState := preload("res://scripts/stages/stage1/stage1_gaksital_fan_wind_skill_state.gd")
const Stage1BossActorRenderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const HighlightResolver := preload("res://scripts/core/victory_highlight_actor_resolver.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")

# (columns, rows, frames) from
# docs/art_candidates/gaksital_chibi_highframe_20261007/gaksital_chibi_highframe_runtime_manifest_v1.json.
const EXPECTED_GRIDS := {
	"idle": Vector3i(4, 5, 19),
	"walk": Vector3i(4, 6, 21),
	"hit": Vector3i(4, 7, 28),
	"fan_throw": Vector3i(5, 8, 37),
	"fan_wind": Vector3i(6, 8, 46),
	"dash_left": Vector3i(4, 5, 20),
	"dash_right": Vector3i(3, 5, 15),
	"turn": Vector3i(4, 6, 24),
	"stun": Vector3i(5, 9, 45),
	"victory": Vector3i(4, 8, 31),
	"victory_loop": Vector3i(6, 7, 42),
	"defeat": Vector3i(5, 8, 40),
	"defeat_slump": Vector3i(4, 7, 27),
	"defeat_loop": Vector3i(6, 6, 36),
}
const MANIFEST_ANCHOR := Vector2(168.75, 262.083)
# The manifest's alpha box of the idle sheet's first cell (the front-step anchor).
const ANCHOR_IDLE_BOX := [68, 66, 245, 262]
const RENDERER_PATH := "res://scripts/stages/stage1/stage1_gaksital_highframe_renderer.gd"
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


class AlwaysReadyCooldown:
	extends RefCounted
	func consume_on_hit(_skill_id: String, _context: Dictionary, _deps: Dictionary) -> bool:
		return true


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_paths_and_grids()
	_verify_staged_prewarm()
	_verify_geometry()
	_verify_priority()
	_verify_fan_throw()
	_verify_fan_wind()
	_verify_hit_and_dash()
	_verify_loops_and_turn()
	_verify_results()
	await _verify_boss_renderer_delegation()
	_verify_highlight_walk()
	_verify_no_load_in_draw()
	_verify_source_contracts()
	if _failures.is_empty():
		print("stage1_gaksital_highframe_sprite_smoke: ok poses=%d cells=%d" % [EXPECTED_GRIDS.size(), _total_cells()])
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_paths_and_grids() -> void:
	_expect(Highframe.POSE_KEYS.size() == EXPECTED_GRIDS.size(), "the renderer should list fourteen poses")
	for key_value in EXPECTED_GRIDS:
		var key := str(key_value)
		var grid: Vector3i = EXPECTED_GRIDS[key]
		_expect(Highframe.POSE_KEYS.has(key), "%s should be a renderer pose" % key)
		_expect(Highframe.MOTION_GRIDS.get(key, Vector3i.ZERO) == grid, "%s grid should match the pack manifest" % key)
		var path := str(Highframe.POSE_PATHS.get(key, ""))
		_expect(path.ends_with("gaksital_%s_chibi_hf_v1_%dx%d.png" % [key, grid.x, grid.y]), "%s should use its v1 high-frame path, got %s" % [key, path])
		_expect(FileAccess.file_exists(path) and FileAccess.file_exists(path + ".import"), "%s sheet and its import settings should exist" % key)
	_expect(Highframe.SOURCE_GROUND_ANCHOR.distance_to(MANIFEST_ANCHOR) < 0.01, "the feet anchor should be the manifest's runtime ground anchor")
	_expect(is_equal_approx(Highframe.SOURCE_CELL_SIZE, 320.0), "cells are the 768px camera at 320px")
	# 공 접촉 시트는 boss_attack_sheet 에 실리므로 정사각이면 안 된다(정사각이면 공용 공 접촉이 16 x 0.045초로 바뀐다).
	var hit: Vector3i = EXPECTED_GRIDS["hit"]
	_expect(hit.x != hit.y and BattleBossSpritePaths.GAKSITAL_BOSS_ATTACK_PATH == Highframe.POSE_PATHS["hit"], "the ball-contact atlas feeds boss_attack_sheet and must stay non-square")
	# 이어하기 화면은 boss_victory_sheet 를 4x2 로 자른다.
	_expect(BattleBossSpritePaths.GAKSITAL_BOSS_VICTORY_PATH.ends_with("gaksital_victory_portal_chibi_hf_v1_4x2.png") and FileAccess.file_exists(BattleBossSpritePaths.GAKSITAL_BOSS_VICTORY_PATH), "the continue portal should be the 4x2 laugh sheet")
	# 걷기는 정면 한 장(좌우 별칭), 옛 8칸·16칸 시트는 쓰지 않는다.
	_expect(BattleBossSpritePaths.GAKSITAL_BOSS_WALK_LEFT_PATH == BattleBossSpritePaths.GAKSITAL_BOSS_WALK_PATH and BattleBossSpritePaths.GAKSITAL_BOSS_WALK_RIGHT_PATH == BattleBossSpritePaths.GAKSITAL_BOSS_WALK_PATH, "one frontal walk should serve both directions")
	for key in Highframe.POSE_PATHS:
		_expect(str(Highframe.POSE_PATHS[key]).find("gaksital_boss_") < 0, "%s should not point at a retired 2026-07 sheet" % str(key))
	var throw_count := _count("fan_throw")
	var wind_count := _count("fan_wind")
	_expect(Highframe.FAN_THROW_RELEASE_CELL > 0 and Highframe.FAN_THROW_RELEASE_CELL < throw_count - 1, "the throw sheet should split the windup and the follow-through")
	_expect(Highframe.FAN_WIND_RELEASE_CELL > 0 and Highframe.FAN_WIND_RELEASE_CELL < wind_count - 1, "the wind sheet should split the charge and the sweep")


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


# 발선: 같은 층 달지 고프레임과 같은 시각 중심 아래 70px. 한 배율·한 발 앵커, 축소는 칸·발 거리를 함께 줄인다.
func _verify_geometry() -> void:
	var renderer := Highframe.new()
	_expect(is_equal_approx(Highframe.FOOT_BELOW_CENTER, DaljiHighframe.FOOT_BELOW_CENTER), "the feet should stand on Dalji's feet line on the same floor")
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
	_expect(rect.has_point(star) and star.y < feet.y - 90.0, "stun stars should orbit the drawn head")
	var small: Dictionary = renderer.place(center, Highframe.DRAW_SIZE * 0.5)
	var small_rect: Rect2 = small["sprite_rect"]
	var small_feet := small_rect.position + Highframe.SOURCE_GROUND_ANCHOR * scale * 0.5
	_expect(small_rect.size.is_equal_approx(rect.size * 0.5) and small_feet.distance_to(center + Vector2(0.0, Highframe.FOOT_BELOW_CENTER * 0.5)) < 0.01, "the boss shrink should scale the cell and the feet offset together")
	# 기준 자세(정지 0번 칸) 몸 키: 보스 기준 86~96px(옛 256px 시트 96~98px).
	var body_px := (float(ANCHOR_IDLE_BOX[3]) - float(ANCHOR_IDLE_BOX[1])) * scale
	_expect(body_px >= 86.0 and body_px <= 96.0, "the anchor body should sit in the boss standard's 86-96 game px, got %.1f" % body_px)


func _verify_priority() -> void:
	var renderer := Highframe.new()
	var context := {
		"boss_defeat_active": true,
		"boss_victory_active": true,
		"active_item_boss_stun_active": true,
		"boss_dash_active": true,
		"boss_fan_throw_active": true,
		"stage1_fan_throw_windup_progress": 0.5,
		"boss_fan_wind_motion_active": true,
		"stage1_fan_wind_charge_progress": 0.5,
		"boss_hit_active": true,
		"boss_is_walking": true,
	}
	_expect(_key(renderer, context) == "defeat", "defeat should outrank every pose")
	context["boss_defeat_active"] = false
	_expect(_key(renderer, context) == "victory", "victory should outrank stun, dash, skills, contact and walk")
	context["boss_victory_active"] = false
	_expect(_key(renderer, context) == "stun", "stun should outrank dash and the skills")
	context["active_item_boss_stun_active"] = false
	_expect(_key(renderer, context) == "dash_right", "a dash should outrank the fan skills")
	context["boss_dash_active"] = false
	_expect(_key(renderer, context) == "fan_throw", "the fan throw windup should outrank the fan wind and contact")
	context["boss_fan_throw_active"] = false
	_expect(_key(renderer, context) == "fan_wind", "the fan wind charge should outrank contact")
	context["boss_fan_wind_motion_active"] = false
	_expect(_key(renderer, context) == "hit", "ball contact should outrank walk")
	context["boss_hit_active"] = false
	_expect(_key(renderer, context) == "walk", "walking should use the frontal walk")
	context["boss_is_walking"] = false
	_expect(_key(renderer, context) == "idle", "idle should be the final fallback")
	for source in ["status_boss_stun_active", "ragnarok_hammer_boss_stun_active", "boss_electric_stun_active", "boss_whip_post_stun_active"]:
		_expect(_key(renderer, {source: true, "boss_fan_throw_active": true}) == "stun", "%s should stun him" % source)
	_expect(_key(renderer, {"boss_dash_active": true, "boss_dash_direction": -1}) == "dash_left", "a left dash should use the left sheet")


func _skill_context() -> Dictionary:
	return {
		"current_stage": 1,
		"stage1_boss_variant": "gaksi",
		"boss_pos": Vector2(330.0, 135.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_hitbox_height": 40.0,
		"player_pos": Vector2(310.0, 650.0),
		"player_paddle_size": Vector2(140.0, 42.0),
		"ball_active": true,
		"ball_pos": Vector2(380.0, 420.0),
		"ball_vel": Vector2(3.0, -4.0),
		"width": 760.0,
		"height": 750.0,
	}


# 부채 던지기: 실제 상태의 0.8초 준비(48프레임)가 해제 칸 앞까지 가고, 부채가 날아가는 순간부터
# 렌더러 시계가 휘두른 뒤 동작을 한 번 돈다.
func _verify_fan_throw() -> void:
	var renderer := Highframe.new()
	var release := int(Highframe.FAN_THROW_RELEASE_CELL)
	var count := _count("fan_throw")
	var state := FanThrowState.new()
	var context := _skill_context()
	_expect(state.activate(context), "the fan throw should activate in a Gaksital battle")
	var draw: Dictionary = state.get_draw_context()
	_expect(bool(draw.get("boss_fan_throw_active", false)) and is_equal_approx(float(draw.get("stage1_fan_throw_windup_progress", -1.0)), 0.0), "a fresh windup should publish progress 0")
	_expect(_key(renderer, draw) == "fan_throw" and _frame(renderer, draw) == 0, "the windup should start the throw clip")
	state.update_and_collide(24.0, {}, context)
	draw = state.get_draw_context()
	var mid := _frame(renderer, draw)
	_expect(mid > 0 and mid < release, "half the windup should sit inside the windup cells, got %d" % mid)
	state.update_and_collide(23.5, {}, context)
	draw = state.get_draw_context()
	_expect(bool(draw.get("boss_fan_throw_active", false)) and _frame(renderer, draw) == release - 1, "the windup should end cocked behind his head")
	state.update_and_collide(1.0, {}, context)
	draw = state.get_draw_context()
	_expect(not bool(draw.get("boss_fan_throw_active", true)) and not (draw.get("stage1_fan_throw_fans", []) as Array).is_empty(), "the fans should launch as the windup ends")
	# 날아가는 부채는 해제 칸에 그려진 부채(어깨 위로 휘두른 부채)에서 출발한다(옛 출발점 패들 가운데 아래는 탈 얼굴 위였다).
	var fans: Array = draw.get("stage1_fan_throw_fans", [])
	var first_fan: Dictionary = fans[0] if not fans.is_empty() else {}
	var launched := Vector2(float(first_fan.get("x", 0.0)), float(first_fan.get("y", 0.0)))
	var drawn_fan := Highframe.fan_release_point(context)
	_expect(launched.distance_to(drawn_fan) < 1.0, "the thrown fan should start from the fan drawn on the release cell (%s vs %s)" % [str(launched), str(drawn_fan)])
	var paddle_center_x := float((context["boss_pos"] as Vector2).x) + float((context["boss_paddle_size"] as Vector2).x) * 0.5
	_expect(drawn_fan.x < paddle_center_x - 30.0, "the drawn fan is whipped over his shoulder, left of the mask")
	_expect(FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_gaksital_fan_throw_skill_state.gd").contains("+ RELEASE_FAN_OFFSET"), "the fan throw state should launch from its release offset")
	# 렌더러 시계: 준비가 끝난 틱에 휘두른 뒤 동작이 해제 칸에서 시작해 FAN_THROW_FOLLOW_SEC 동안 끝 칸까지 간다.
	var clocked := Highframe.new()
	clocked.call("_update_motion_state", 0.016, 100.0, {"boss_fan_throw_active": true})
	clocked.call("_update_motion_state", 0.016, 100.0, {})
	_expect(_key(clocked, {}) == "fan_throw" and _frame(clocked, {}) == release, "the release tick should show the whip on the release cell")
	clocked.call("_update_motion_state", Highframe.FAN_THROW_FOLLOW_SEC * 0.98 - 0.016, 100.0, {})
	_expect(_frame(clocked, {}) == count - 1, "the follow-through should end on the throw sheet's last cell")
	clocked.call("_update_motion_state", 0.05, 100.0, {})
	_expect(_key(clocked, {}) != "fan_throw", "after the follow-through the throw pose should end")
	# 휘두른 뒤 동작은 스턴·결과·돌진이 끼어들면 버린다.
	var cut := Highframe.new()
	cut.call("_update_motion_state", 0.016, 100.0, {"boss_fan_throw_active": true})
	cut.call("_update_motion_state", 0.016, 100.0, {"boss_dash_active": true})
	cut.call("_update_motion_state", 0.016, 100.0, {})
	_expect(_key(cut, {}) != "fan_throw", "a dash that takes over should drop the follow-through")


# 부채바람: 실제 상태의 1.2초 충전(72프레임) 동안 원을 그리고, 소용돌이가 생기는 충전 끝에 크게 부치는 칸으로 넘어간다.
func _verify_fan_wind() -> void:
	var renderer := Highframe.new()
	var release := int(Highframe.FAN_WIND_RELEASE_CELL)
	var count := _count("fan_wind")
	var state := FanWindState.new()
	var context := _skill_context()
	_expect(state.try_consume_boss_hit(context, {"stage1_gaksital_boss_skill_cooldown_state": AlwaysReadyCooldown.new()}), "the fan wind should start charging on a ready boss hit")
	var draw: Dictionary = state.get_draw_context()
	_expect(_key(renderer, draw) == "fan_wind" and _frame(renderer, draw) == 0, "the charge should start the wind clip")
	state.update_and_collide(36.0, {}, context)
	draw = state.get_draw_context()
	var mid := _frame(renderer, draw)
	_expect(mid > 0 and mid < release, "half the charge should stir inside the charge cells, got %d" % mid)
	state.update_and_collide(35.5, {}, context)
	draw = state.get_draw_context()
	_expect(bool(draw.get("boss_fan_wind_motion_active", false)) and _frame(renderer, draw) == release - 1, "the charge should end just before the sweep")
	state.update_and_collide(1.0, {}, context)
	draw = state.get_draw_context()
	_expect(not bool(draw.get("boss_fan_wind_motion_active", true)) and bool(draw.get("stage1_fan_wind_active", false)), "the vortex should spawn as the charge ends")
	var clocked := Highframe.new()
	clocked.call("_update_motion_state", 0.016, 100.0, {"boss_fan_wind_motion_active": true})
	clocked.call("_update_motion_state", 0.016, 100.0, {})
	_expect(_key(clocked, {}) == "fan_wind" and _frame(clocked, {}) == release, "the spawn tick should show the big forward sweep")
	clocked.call("_update_motion_state", Highframe.FAN_WIND_FOLLOW_SEC * 0.98 - 0.016, 100.0, {})
	_expect(_frame(clocked, {}) == count - 1, "the settle should end on the wind sheet's last cell")
	clocked.call("_update_motion_state", 0.05, 100.0, {})
	_expect(_key(clocked, {}) != "fan_wind", "after the settle the wind pose should end")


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
	var throwing := {"boss_fan_throw_active": true}
	renderer.call("_update_motion_state", 0.05, 97.0, throwing)
	renderer.call("_update_motion_state", 0.05, 94.0, throwing)
	_expect(not bool(renderer.get("_turn_active")) and int(renderer.get("_facing")) == -1, "a reversal hidden by the fan throw should re-face without a late twirl")


func _verify_results() -> void:
	var renderer := Highframe.new()
	var delay := Highframe.MATCH_DEFEAT_SLUMP_DELAY_SEC
	var scoreboard_constants: Dictionary = (load("res://scripts/hud/scoreboard_state.gd") as GDScript).get_script_constant_map()
	_expect(is_equal_approx(delay, float(scoreboard_constants.get("SCOREBOARD_TOTAL_DURATION", -1.0)) + 0.05), "the sit-down should wait until the point's scoreboard has closed")
	var won := {"boss_victory_active": true, "boss_result_elapsed": 0.72}
	_expect(_key(renderer, won) == "victory" and _frame(renderer, won) == int(floor(0.5 * _count("victory"))), "the hop and the fan fling should follow the result clock over 1.44 s")
	won["boss_result_elapsed"] = 1.5
	_expect(_key(renderer, won) == "victory_loop", "after the fling he keeps laughing")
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


# 1층 보스 렌더러: gaksi 변형이면 각시탈 렌더러가 고르고 배치하며, 포도대장은 자기 고프레임 렌더러로 간다.
func _verify_boss_renderer_delegation() -> void:
	var actor := Stage1BossActorRenderer.new()
	var gaksital: Object = actor.get("gaksital_highframe_renderer")
	gaksital.prewarm_assets()
	var context := {"current_stage": 1, "stage1_boss_variant": "gaksi", "boss_pos": Vector2(330.0, 25.0), "boss_paddle_size": Vector2(100.0, 40.0)}
	var selection: Dictionary = actor._select_sheet(context)
	_expect(str(selection.get("anchor", "")) == "gaksital" and str(selection.get("key", "")) == "idle" and selection.get("texture") is Texture2D, "the gaksi variant should hand the pose to the mask dancer's renderer")
	var before := float(gaksital.get("time_sec"))
	var static_texture := ImageTexture.create_from_image(Image.create(768, 768, false, Image.FORMAT_RGBA8))
	var podo := context.duplicate()
	podo["stage1_boss_variant"] = "podo"
	podo["boss_idle_sheet"] = static_texture
	var podo_selection: Dictionary = actor._select_sheet(podo)
	_expect(podo_selection.get("texture") != static_texture and str(podo_selection.get("anchor", "pododaejang")) == "pododaejang", "Pododaejang draws from his own high-frame renderer (2026-10-08)")
	_expect(is_equal_approx(float(gaksital.get("time_sec")), before), "Pododaejang draws should not advance the mask dancer's clocks")
	var source := FileAccess.get_file_as_string(BOSS_RENDERER_PATH)
	_expect(source.contains("var gaksital_placed: Dictionary = gaksital_highframe_renderer.place(boss_visual_rect.get_center(), boss_draw_size)"), "the boss renderer should place the mask dancer's cell from his renderer")
	_expect(not source.contains("GAKSITAL_STATIC_") and not source.contains("_gaksital_static_selection"), "the retired 3x3 Gaksital grid path should be gone")
	# 실제 draw(): 트리에 붙은 CanvasItem 의 _draw() 안에서 각시탈 분기(place 배치·그림자·몸 사각형)가 오류 없이 돈다.
	var probe := DrawProbe.new()
	probe.actor = actor
	probe.context = context.duplicate()
	probe.context["boss_hitbox_height"] = 40.0
	probe.context["boss_sprite_draw_size"] = Highframe.DRAW_SIZE
	probe.context["boss_visual_center_y_offset"] = 25.0
	root.add_child(probe)
	gaksital.set("_last_placed", {})
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(probe.drawn > 0, "the production draw should run inside _draw()")
	var visual_center := Vector2(380.0, 25.0 + 20.0 + 25.0)
	var expected_cell := Highframe.cell_target_rect(Highframe.feet_from_visual_center(visual_center))
	var placed_rect: Rect2 = (gaksital.call("get_debug_last_placed") as Dictionary).get("sprite_rect", Rect2())
	_expect(placed_rect.is_equal_approx(expected_cell), "the production draw should place the cell through the mask dancer's renderer, got %s" % str(placed_rect))
	probe.queue_free()
	await process_frame


# 승리 하이라이트: 걷기는 선언 격자와 같은 발·칸으로 다시 그린다.
func _verify_highlight_walk() -> void:
	var walk_texture := ProjectResourceLoader.get_cached_texture(str(Highframe.POSE_PATHS["walk"]))
	var context := {
		"current_stage": 1, "stage1_boss_variant": "gaksi",
		"boss_is_walking": true, "boss_walk_right_sheet": walk_texture, "boss_walk_left_sheet": walk_texture,
		"boss_sprite_frame": 8, "boss_walk_frame_count": 16, "boss_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0), "boss_hitbox_height": 40.0, "boss_visual_center_y_offset": 25.0,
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
	var visual_center := Vector2(380.0, 25.0 + 20.0 + 25.0)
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
	_expect(not source.contains("stage1_gaksital_fan_throw_skill_state.gd") and not source.contains("stage1_gaksital_fan_wind_skill_state.gd"), "the renderer reads the skills' published progress, not their states (the replay resolver preloads it)")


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
