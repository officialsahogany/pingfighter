extends SceneTree

const VariantState := preload("res://scripts/stages/stage3/stage3_boss_variant_skill_state.gd")
const SpriteRenderer := preload("res://scripts/stages/stage3/stage3_oktoseonja_sprite_renderer.gd")
const VariantRenderer := preload("res://scripts/stages/stage3/stage3_variant_boss_renderer.gd")
const BossAnimationState := preload("res://scripts/characters/boss_actor_animation_state.gd")
const ScoreboardState := preload("res://scripts/hud/scoreboard_state.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const SpriteContextBuilder := preload("res://scripts/core/battle_update_effects_sprite_context_builder.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const Stage3ActorRenderer := preload("res://scripts/stages/stage3/stage3_actor_renderer.gd")
const StageDebugPicker := preload("res://scripts/core/stage_debug_picker.gd")
# Expected cells from the pack manifest
# (docs/art_candidates/oktoseonja_highframe_20260927/oktoseonja_highframe_runtime_manifest_v4.json).
const TOTAL_CELLS := 361
const HIT_FLASH_CELL := 15
const BURST_CELL_AT_095 := 22
# Highest walk cell (the top of a hop): alpha top row in 320px cell space.
const WALK_APEX_TOP_CELL_Y := 25.0
# The top scoreboard covers the lane above game y 44 while the boss rides y 25.
const LANE_BOSS_Y := 25.0
const SCOREBOARD_BAND_BOTTOM := 44.0
const STUN_STAR_ORBIT := 8.0
var failures: Array[String] = []


class ImmediatePrewarm:
	extends RefCounted

	func prewarm_assets_step() -> bool:
		return true


class ActorRegistry:
	extends RefCounted

	var actor: Object

	func get_instance(key: String) -> Object:
		return actor if key == "stage3_actor_renderer" else null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var state := VariantState.new()
	var renderer := SpriteRenderer.new()
	var context := {"current_stage": 3, "stage_boss_variant": "alice", "boss_vel": 0.0,
		"ball_active": false, "waiting_for_serve": true}
	state.sync_variant_for_stage_entry(context)
	state.update(0.05, context)
	var draw: Dictionary = state.get_actor_draw_context()
	_check(renderer.resolve_motion(draw) == "idle" and renderer.resolve_frame(draw, "idle") == 1, "idle runs its 27 cells over 1.125 s through production state")
	state.update(0.05, context)
	draw = state.get_actor_draw_context()
	_check(renderer.resolve_frame(draw, "idle") == 2, "idle keeps advancing on the Alice clock")

	context["boss_vel"] = -6.0
	state.update(0.05, context)
	draw = state.get_actor_draw_context()
	_check(renderer.resolve_frame(draw, "walk") == 0, "walking restarts the loop")
	_check(renderer.resolve_motion(draw) == "walk", "left travel uses the frontal bunny hop")
	_check(not draw["oktoseonja_turn_active"], "the first step after reset only picks a facing")
	state.update(0.05, context)
	draw = state.get_actor_draw_context()
	_check(renderer.resolve_frame(draw, "walk") == 1, "the hop runs its 22 cells over 0.92 s")
	_check(not draw["oktoseonja_turn_active"], "walking off a round reset never twirls, even past the 80 ms hold")

	context["boss_vel"] = 6.0
	state.update(0.05, context)
	draw = state.get_actor_draw_context()
	_check(not draw["oktoseonja_turn_active"], "a reversal holds 80 ms before twirling")
	_check(renderer.resolve_motion(draw) == "walk", "right travel uses the same frontal hop")
	state.update(0.05, context)
	draw = state.get_actor_draw_context()
	_check(draw["oktoseonja_turn_active"] and renderer.resolve_frame(draw, "turn") == 0, "a held reversal starts the twirl")
	_check(renderer.resolve_motion(draw) == "turn", "the twirl outranks walking")
	for _tick in range(4):
		state.update(0.05, context)
	_check(renderer.resolve_frame(state.get_actor_draw_context(), "turn") == 8, "twirl cells follow the 0.44 s progress")
	for _tick in range(6):
		state.update(0.05, context)
	draw = state.get_actor_draw_context()
	_check(not draw["oktoseonja_turn_active"], "the twirl ends after 0.44 s")
	_check(renderer.resolve_motion(draw) == "walk", "walking resumes after the twirl")
	context["boss_vel"] = -6.0
	state.update(0.05, context)
	context["boss_vel"] = 6.0
	state.update(0.05, context)
	_check(not state.get_actor_draw_context()["oktoseonja_turn_active"], "a reversal shorter than the hold does not twirl")

	var alice: Object = state.alice_state
	alice._activate_mirror({})
	draw = state.get_actor_draw_context()
	_check(renderer.resolve_motion(draw) == "mirror_cast" and renderer.resolve_frame(draw, "mirror_cast") == 0, "mirror world starts the mirror cast")
	for _tick in range(9):
		state.update(0.05, context)
	draw = state.get_actor_draw_context()
	_check(renderer.resolve_frame(draw, "mirror_cast") == 14, "mirror cast follows the banner window")
	for _tick in range(9):
		state.update(0.05, context)
	draw = state.get_actor_draw_context()
	_check(float(draw["oktoseonja_mirror_cast_progress"]) < 0.0 and renderer.resolve_motion(draw) != "mirror_cast", "mirror cast ends with the banner")
	alice._activate_rabbits()
	draw = state.get_actor_draw_context()
	_check(renderer.resolve_motion(draw) == "rabbit_cast" and renderer.resolve_frame(draw, "rabbit_cast") == 0, "rabbit windup starts the summon cast")
	_check(renderer.resolve_frame({"stage3_alice_rabbit_windup_ratio": 0.01}, "rabbit_cast") == renderer.frame_count("rabbit_cast") - 1, "the jade burst meets the launch")

	var animation := BossAnimationState.new()
	animation.trigger_hit(0.0, true)
	var hit_context := {"boss_hit_frame_count": 8, "boss_hit_frame_speed": 0.075}
	for _tick in range(4):
		animation.update(0.075, hit_context)
	var hit_draw: Dictionary = animation.get_draw_context()
	_check(is_equal_approx(float(hit_draw.get("boss_hit_progress", -1.0)), 0.5), "shared hit clock publishes a continuous progress")
	_check(renderer.resolve_frame(hit_draw, "hit") == HIT_FLASH_CELL, "the contact apex lands on the first mirror flash cell")
	animation.update(0.03, hit_context)
	_check(float(animation.get_draw_context()["boss_hit_progress"]) > 0.5, "hit progress moves between the eight shared steps")
	_check(renderer.resolve_frame({"boss_hit_frame": 4}, "hit") > HIT_FLASH_CELL, "legacy hit step still maps onto the high-frame sheet")

	var priority := {"oktoseonja_loop_motion": "walk_right", "oktoseonja_turn_active": true}
	_check(renderer.resolve_motion(priority) == "turn", "turn above walk")
	priority["stage3_alice_hit_ratio"] = 1.0
	_check(renderer.resolve_motion(priority) == "turn", "ball contact bob must not select stun or hit")
	priority["boss_hit_active"] = true
	_check(renderer.resolve_motion(priority) == "hit", "contact swing above turn")
	priority["oktoseonja_mirror_cast_progress"] = 0.5
	_check(renderer.resolve_motion(priority) == "mirror_cast", "mirror cast above contact swing")
	priority["stage3_alice_rabbit_windup_ratio"] = 0.5
	_check(renderer.resolve_motion(priority) == "rabbit_cast", "rabbit summon above contact swing")
	priority["boss_dash_active"] = true
	priority["boss_dash_direction"] = -1
	_check(renderer.resolve_motion(priority) == "dash_left", "native left dash above skills")
	priority["boss_dash_direction"] = 1
	_check(renderer.resolve_motion(priority) == "dash_right", "native right dash")
	priority["boss_dash_direction"] = 0
	priority["oktoseonja_facing"] = -1
	_check(renderer.resolve_motion(priority) == "dash_left", "a directionless dash follows the facing")
	priority["active_item_boss_stun_active"] = true
	_check(renderer.resolve_motion(priority) == "stun", "stun above dash")
	priority["boss_victory_active"] = true
	_check(renderer.resolve_motion(priority) == "victory", "victory above stun")
	priority["boss_defeat_active"] = true
	_check(renderer.resolve_motion(priority) == "defeat", "defeat wins conflicting result")
	_verify_stun_and_result_contract(renderer)

	var total_frames := 0
	for motion in SpriteRenderer.MOTIONS:
		var count: int = renderer.frame_count(motion)
		total_frames += count
		for frame in range(count):
			_check(renderer.resolve_frame(_cell_context(motion, frame), motion) == frame, "every declared cell is reachable: %s %d" % [motion, frame])
	_check(total_frames == TOTAL_CELLS, "high-frame set keeps every chosen AutoSprite cell")
	_check(renderer.frame_count("walk") >= 16 and renderer.frame_count("victory") >= 24, "walk and victory are high-frame sheets")
	_check(renderer.resolve_frame({"boss_dash_progress": 1.0}, "dash_right") == renderer.frame_count("dash_right") - 1, "dash end stays within atlas")
	var base_rect := renderer.destination_rect({})
	_check(base_rect.size == SpriteRenderer.DRAW_SIZE, "one walking scale for every pose")
	_check(renderer.destination_rect({"boss_dash_direction": -1.0}) == base_rect, "left dash never flips mirror hand")
	_check(renderer.destination_rect({"boss_defeat_active": true}) == base_rect, "collapsed body retains ground transform")
	_verify_scoreboard_clearance(renderer)

	state.reset_round()
	draw = state.get_actor_draw_context()
	_check(draw["oktoseonja_loop_motion"] == "idle" and is_zero_approx(float(draw["oktoseonja_loop_elapsed"])), "round cleanup resets pose")
	_check(not draw["oktoseonja_turn_active"] and draw["oktoseonja_facing"] == 0, "round cleanup clears the twirl and facing")
	var before: Dictionary = draw.duplicate(true)
	context["stage_boss_variant"] = "teddy_bear"
	state.update(0.05, context)
	_check(not state.get_actor_draw_context().has("oktoseonja_loop_motion"), "other variant does not leak rabbit pose")
	_check(is_zero_approx(float(before["oktoseonja_loop_elapsed"])), "published snapshot stable")
	_verify_stage3_contact_clock_class()

	var facade := VariantRenderer.new()
	var steps := 0
	while not facade.prewarm_assets_step() and steps < 5000:
		steps += 1
		await process_frame
	var sprite: Object = facade.oktoseonja_sprite_renderer
	_check(sprite.is_ready() and sprite.textures.size() == SpriteRenderer.MOTIONS.size(), "production facade prewarms every declared grid")
	for motion in SpriteRenderer.MOTIONS:
		var grid: Vector3i = SpriteRenderer.MOTION_GRIDS[motion]
		var texture: Variant = sprite.textures.get(motion, null)
		_check(texture is Texture2D and (texture as Texture2D).get_size() == SpriteRenderer.CELL_SIZE * Vector2(grid.x, grid.y), "atlas grid authority: " + motion)
		# load_texture decodes the source PNG into an uncompressed ImageTexture in
		# editor runs (about 4x the BPTC VRAM); the renderer must hold the import.
		_check(texture is Texture2D and not (texture is ImageTexture), "%s holds the imported VRAM-compressed sheet, not a raw PNG ImageTexture (%s)" % [motion, (texture as Object).get_class() if texture != null else "null"])
		_check((sprite.regions.get(motion, []) as Array).size() == grid.z, "declared cell count: " + motion)
		_check(texture is Texture2D and str((texture as Texture2D).resource_path).begins_with(SpriteRenderer.ASSET_ROOT), "sheet path under the painted root: " + motion)
	var prewarm_time: int = sprite.prewarm_usec
	facade.prewarm_assets_step()
	_check(prewarm_time == sprite.prewarm_usec, "repeat prewarm performs no loads")
	_check(not sprite.draw(null, {"stage_boss_variant": "alice"}), "missing canvas is safe")
	facade = null
	state = null
	_verify_f5_debug_picker_prewarm()
	if failures.is_empty():
		print("stage3_oktoseonja_sprite_smoke: ok (%d painted high-frame sheets / %d cells, state clocks, twirl, casts, hit progress, stun, result reactions, scoreboard clearance, contact clock class, imported sheets, priority, reset, prewarm)" % [SpriteRenderer.MOTIONS.size(), TOTAL_CELLS])
		quit(0)
	else:
		for failure in failures:
			push_error(failure)
		quit(1)


# One declared cell through the same elapsed-time / progress keys the
# production owners publish.
func _cell_context(motion: String, frame: int) -> Dictionary:
	var count := float(SpriteRenderer.MOTION_GRIDS[motion].z)
	var progress := (float(frame) + 0.25) / count
	var cycle := float(SpriteRenderer.LOOP_CYCLE_SEC.get(motion, 1.0))
	var loop_elapsed := (float(frame) + 0.5) / count * cycle
	var once: Dictionary = SpriteRenderer.ONCE_SEC
	var slump := SpriteRenderer.MATCH_DEFEAT_SLUMP_DELAY_SEC
	var result_elapsed := {
		"victory": progress * float(once["victory"]),
		"victory_loop": float(once["victory"]) + loop_elapsed,
		"defeat": progress * float(once["defeat"]),
		"defeat_slump": slump + progress * float(once["defeat_slump"]),
		"defeat_loop": slump + float(once["defeat_slump"]) + loop_elapsed,
	}
	return {"oktoseonja_loop_elapsed": loop_elapsed, "oktoseonja_stun_elapsed": loop_elapsed,
		"boss_result_elapsed": float(result_elapsed.get(motion, 0.0)), "boss_hit_progress": progress,
		"oktoseonja_turn_progress": progress, "boss_dash_progress": progress,
		"oktoseonja_mirror_cast_progress": progress, "stage3_alice_rabbit_windup_ratio": 1.0 - progress}


func _verify_stun_and_result_contract(renderer: Object) -> void:
	for key in ["active_item_boss_stun_active", "status_boss_stun_active", "ragnarok_hammer_boss_stun_active", "boss_electric_stun_active"]:
		_check(renderer.resolve_motion({key: true}) == "stun", "stun route: " + key)
	var busy := {"active_item_boss_stun_active": true, "boss_dash_active": true, "boss_hit_active": true,
		"stage3_alice_rabbit_windup_ratio": 0.5, "oktoseonja_mirror_cast_progress": 0.5, "oktoseonja_turn_active": true}
	_check(renderer.resolve_motion(busy) == "stun", "stun above dash, casts, contact and twirl")
	_check(renderer.resolve_frame({"oktoseonja_stun_elapsed": 0.65}, "stun") == 19, "the X-eyed sway loops its 38 cells over 1.3 s")
	_check(renderer.resolve_motion({"boss_victory_active": true, "boss_result_elapsed": 0.95}) == "victory", "a won point plays the burst once")
	_check(renderer.resolve_frame({"boss_result_elapsed": 0.95}, "victory") == BURST_CELL_AT_095, "burst cell follows the result clock")
	_check(renderer.resolve_motion({"boss_victory_active": true, "boss_result_elapsed": 1.74}) == "victory_loop", "the laugh loops after the burst")
	_check(SpriteRenderer.MATCH_DEFEAT_SLUMP_DELAY_SEC > ScoreboardState.SCOREBOARD_TOTAL_DURATION, "the slump starts only after the scoreboard")
	var point_loss := {"boss_defeat_active": true, "boss_result_elapsed": ScoreboardState.SCOREBOARD_TOTAL_DURATION}
	_check(renderer.resolve_motion(point_loss) == "defeat" and renderer.resolve_frame(point_loss, "defeat") == renderer.frame_count("defeat") - 1, "a lost point stays standing on its last droop for the whole scoreboard")
	var slump_start: float = SpriteRenderer.MATCH_DEFEAT_SLUMP_DELAY_SEC
	_check(renderer.resolve_motion({"boss_defeat_active": true, "boss_result_elapsed": slump_start + 0.3}) == "defeat_slump", "the match-end loot phase sits down")
	_check(renderer.resolve_motion({"boss_defeat_active": true, "boss_result_elapsed": slump_start + 0.6 + 0.8}) == "defeat_loop", "then sulks on a loop")
	_check(renderer.resolve_motion({"boss_defeat_active": true, "boss_victory_active": true, "active_item_boss_stun_active": true, "boss_result_elapsed": 0.2}) == "defeat", "defeat above victory and stun")
	_check(renderer.resolve_motion({"boss_victory_active": true, "active_item_boss_stun_active": true, "boss_result_elapsed": 0.2}) == "victory", "victory above stun")
	# Without a published result clock the renderer clock drives the reaction
	# and restarts whenever the result changes.
	var clocked := SpriteRenderer.new()
	var won := {"boss_victory_active": true}
	clocked.advance_result_clock(won, 0.0)
	for _tick in range(19):
		clocked.advance_result_clock(won, 0.05)
	_check(clocked.resolve_motion(won) == "victory" and clocked.resolve_frame(won, "victory") == BURST_CELL_AT_095, "without a published result clock the renderer clock drives the burst")
	var lost := {"boss_defeat_active": true}
	clocked.advance_result_clock(lost, 0.05)
	_check(clocked.resolve_frame(lost, "defeat") == 0, "a new result restarts the renderer clock")
	clocked.advance_result_clock(lost, 9.0)
	_check(is_equal_approx(float(clocked._result_time), 0.1), "one long hitch advances the result clock by at most 0.1 s")
	_check(clocked.resolve_frame({"boss_defeat_active": true, "boss_result_elapsed": 0.0}, "defeat") == 0, "a published result clock wins over the renderer clock")
	clocked.advance_result_clock({"boss_defeat_active": true, "boss_soul_snapshot": true}, 0.0)
	var soul_before: float = clocked._result_time
	var probe_canvas := Node2D.new()
	clocked.draw(probe_canvas, {"stage_boss_variant": "alice", "boss_soul_snapshot": true})
	_check(is_equal_approx(float(clocked._result_time), soul_before), "a soul-snapshot draw never moves the result clock")
	probe_canvas.free()


func _verify_scoreboard_clearance(renderer: Object) -> void:
	# Feet ride the hitbox middle + GROUND_OFFSET_Y; the highest walk cell must
	# keep both ear tips below the top scoreboard band.
	var scale: float = SpriteRenderer.DRAW_SIZE.y / SpriteRenderer.CELL_SIZE.y
	var feet_y: float = LANE_BOSS_Y + 20.0 + SpriteRenderer.GROUND_OFFSET_Y
	var ear_y: float = feet_y - (SpriteRenderer.GROUND_ANCHOR.y - WALK_APEX_TOP_CELL_Y) * scale
	_check(ear_y >= SCOREBOARD_BAND_BOTTOM + 2.0, "walk hop apex ears stay below the scoreboard band (ear y %.1f)" % ear_y)
	var rect: Rect2 = renderer.destination_rect({"boss_pos": Vector2(330.0, LANE_BOSS_Y), "boss_paddle_size": Vector2(100.0, 40.0)})
	_check(is_equal_approx(rect.position.y + SpriteRenderer.GROUND_ANCHOR.y * scale, feet_y), "draw rect puts the feet anchor on the ground line")
	# The shared stun ring sits on the crown: below the scoreboard, above the body.
	var ring_y: float = LANE_BOSS_Y + 20.0 - 22.0 + float(renderer.status_overlay_y_offset())
	_check(ring_y - STUN_STAR_ORBIT >= SCOREBOARD_BAND_BOTTOM, "stun stars orbit below the scoreboard band (ring y %.1f)" % ring_y)
	_check(ring_y <= feet_y - 60.0 and ring_y >= ear_y, "stun stars orbit the rabbit's crown")


func _verify_f5_debug_picker_prewarm() -> void:
	# F5 skips the normal stage-entry warmup and the renderer never loads in draw,
	# so the picker's Stage 3 branch must prewarm the sheets through the actor owner.
	var actor := Stage3ActorRenderer.new()
	var immediate := ImmediatePrewarm.new()
	actor.playfield_renderer = immediate
	actor.player_renderer = immediate
	actor.boss_renderer = immediate
	actor.skill_effect_renderer = immediate
	actor.alice_mirror_presentation = immediate
	actor.commando_firearm_renderer = immediate
	var registry := ActorRegistry.new()
	registry.actor = actor
	var sprite: Object = actor.variant_boss_renderer.oktoseonja_sprite_renderer
	_check(not sprite.is_ready(), "a fresh Stage 3 actor starts with cold Oktoseonja sheets")
	StageDebugPicker.new()._prewarm_selected_stage_modules(null, registry, 3)
	_check(sprite.is_ready(), "the F5 Stage 3 selection prewarms the Oktoseonja sheets through the actor owner")
	registry.actor = null


func _verify_stage3_contact_clock_class() -> void:
	# Oktoseonja plays the shared contact clock that the Stage 3 attack sheet
	# selects. A square >= 512 attack sheet would switch every Stage 3 boss to
	# 16 steps x 0.045 s and move the predicted contact window.
	var textures := {}
	for spec in BattleResources.new()._get_stage3_boss_texture_specs(false):
		if "boss_attack_sheet" in spec.get("keys", []):
			var texture: Texture2D = ProjectResourceLoader.load_texture(str(spec.get("path", "")))
			for key in spec.get("keys", []):
				textures[key] = texture
	var sprite_context: Dictionary = SpriteContextBuilder.new().build_context(textures, "smasher")
	_check(bool(sprite_context.get("boss_has_hit_sprite", false)), "the Stage 3 attack sheet enables the shared contact swing")
	_check(int(sprite_context.get("boss_hit_frame_count", 0)) == 8, "the Stage 3 contact clock keeps 8 steps")
	_check(is_equal_approx(float(sprite_context.get("boss_hit_frame_speed", 0.0)), 0.075), "the Stage 3 contact clock keeps 0.075 s steps")
	var attack: Variant = textures.get("boss_attack_sheet", null)
	_check(attack is Texture2D and not str((attack as Texture2D).resource_path).contains("oktoseonja"), "Oktoseonja sheets stay off the shared attack key")


func _check(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
