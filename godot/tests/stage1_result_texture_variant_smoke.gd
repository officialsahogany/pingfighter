extends SceneTree

const Resources := preload("res://scripts/resources/battle_resources.gd")
const ProjectLoader := preload("res://scripts/resources/project_resource_loader.gd")
const ScoreEvent := preload("res://scripts/core/match_score_event_controller.gd")
const BootPrewarm := preload("res://scripts/core/battle_boot_resource_prewarm_controller.gd")
const FramePrewarm := preload("res://scripts/core/battle_result_prewarm_frame_coordinator.gd")
const Scoreboard := preload("res://scripts/hud/scoreboard_state.gd")
const ActorContext := preload("res://scripts/core/battle_draw_actor_context.gd")
const BossRenderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const ContinueScene := preload("res://scripts/core/defeat_continue_scene_renderer.gd")
const ContinueProjection := preload("res://scripts/core/defeat_continue_visual_projection.gd")

class ModuleRegistry extends RefCounted:
	var resources: Object
	func get_instance(key: String) -> Object:
		return resources if key == "battle_resources" else null

class BattleOwner extends Node:
	var stage1_boss_variant := "podo"
	var current_stage := 1
	var selected_character_type := "smasher"
	var perk_fusion_overload_speed_cap := 0.0
	var perk_fusion_overload_speed_cap_frames := 0.0

class NonterminalScore extends RefCounted:
	func score_for(side: String) -> Dictionary:
		return {"player_score": int(side == "player"), "boss_score": int(side == "boss"),
			"match_finished": false, "win_goal": 5, "next_player_serves": side == "boss"}

class MissingVariantScore extends ScoreEvent:
	func _build_score_result_texture_context(side: String, deps: Dictionary = {}) -> Dictionary:
		var context := super._build_score_result_texture_context(side, deps)
		context.erase("stage1_boss_variant")
		return context

class RenderCanvas extends Node2D:
	var cases: Array = []
	var renderer := BossRenderer.new()
	func _draw() -> void:
		draw_rect(Rect2(0, 0, 760, 750), Color("20232a"))
		for i in range(cases.size()):
			var ctx: Dictionary = cases[i]["actor"].duplicate()
			ctx["boss_pos"] = Vector2(130 + (i % 2) * 380, 160 + (i >> 1) * 350)
			ctx["boss_paddle_size"] = Vector2(110, 18)
			renderer.draw(self, ctx, Vector2.ZERO)
			draw_string(ThemeDB.fallback_font, Vector2(40 + (i % 2) * 380, 80 + (i >> 1) * 350),
				str(cases[i]["variant"]) + " / " + str(cases[i]["side"]) + " scored", HORIZONTAL_ALIGNMENT_LEFT, -1, 20)

var _failures: Array[String] = []
var _resources: Object
var _scoreboard := Scoreboard.new()
var _cases: Array = []
var _receipts: Array = []

func _init() -> void:
	_run.call_deferred()

func _get_module(key: String) -> Object:
	if key == "battle_resources": return _resources
	if key == "scoreboard_state": return _scoreboard
	return null

func _run() -> void:
	var reverse := OS.get_environment("P2_RESULT_VARIANT_REVERSE") == "1"
	var only := OS.get_environment("P2_RESULT_VARIANT_ONLY")
	for variant in ["podo", "gaksi"]:
		if not only.is_empty() and only != variant: continue
		await _verify_variant(variant, reverse)
	if DisplayServer.get_name() != "headless":
		root.size = Vector2i(760, 750)
		root.content_scale_size = Vector2i(760, 750)
		var canvas := RenderCanvas.new()
		canvas.cases = _cases
		root.add_child(canvas)
		await process_frame
		canvas.queue_redraw()
		await RenderingServer.frame_post_draw
		var output := OS.get_environment("P2_RESULT_VARIANT_OUTPUT")
		if not output.is_empty():
			var viewport_texture := root.get_texture()
			var capture := viewport_texture.get_image()
			_expect(capture.save_png(output.path_join("result_variants.png")) == OK, "capture must save")
			var file := FileAccess.open(output.path_join("receipts.json"), FileAccess.WRITE)
			file.store_string(JSON.stringify({"reverse": reverse, "cases": _receipts, "failures": _failures}, "\t"))
		canvas.queue_free()
		await process_frame
	_cases.clear()
	_resources = null
	_scoreboard = null
	ProjectLoader.clear_caches()
	await process_frame
	if _failures.is_empty():
		print("stage1_result_texture_variant_smoke: ok")
		quit(0)
	else:
		for failure in _failures: push_error(failure)
		quit(1)

func _verify_variant(variant: String, reverse: bool) -> void:
	var owner := BattleOwner.new()
	owner.stage1_boss_variant = variant
	root.add_child(owner)
	_resources = Resources.new()
	var texture_controller: Object = _resources.get("_result_texture_prewarm_controller")
	texture_controller.set("_trace_enabled", true)
	var boot := BootPrewarm.new()
	var actor_builder := ActorContext.new()
	var sheet_selector := BossRenderer.new()
	var loaded := false
	for _frame in range(1200):
		loaded = boot.prewarm_round_result_textures_step(owner, _get_module)
		if loaded: break
		await process_frame
	_expect(loaded, variant + " loading barrier must finish")
	var expected_victory: String = Resources.PODODAEJANG_BOSS_VICTORY_PATH if variant == "podo" else Resources.GAKSITAL_BOSS_VICTORY_PATH
	var expected_defeat: String = Resources.PODODAEJANG_BOSS_DEFEAT_PATH if variant == "podo" else Resources.GAKSITAL_BOSS_DEFEAT_PATH
	if variant == "gaksi":
		# Stage entry makes his battle reaction sheets resident (the high-frame renderer plays them
		# in battle); the result prewarm brings the portal and the defeat reaction.
		ProjectLoader.load_imported_texture(Resources.GAKSITAL_BOSS_VICTORY_REACTION_PATH)
	for side in ["player", "boss"]:
		_scoreboard = Scoreboard.new()
		var event: Object = MissingVariantScore.new() if reverse else ScoreEvent.new()
		event.handle_score_event(side, {"owner": owner, "score_state": NonterminalScore.new(),
			"battle_resources": _resources, "scoreboard_state": _scoreboard}, {})
		_scoreboard.timer = 0.5
		var coordinator := FramePrewarm.new()
		for _frame in range(1200):
			coordinator.update(owner, _get_module)
			if not _resources.has_result_texture_prewarm_work(): break
			await process_frame
		_expect(not _resources.has_result_texture_prewarm_work(), variant + " score queue must complete")
		var receipt: Dictionary = texture_controller.get_diagnostics()
		_expect(int(receipt.get("threaded_requests", -1)) == 0, "%s/%s score threaded requests must be zero" % [variant, side])
		_expect(receipt.get("jobs", [null]).is_empty(), "%s/%s score jobs must be empty" % [variant, side])
		var cache: Dictionary = _resources.get_resource_cache()
		var pre_draw_paths := {"victory": _path(cache.get("boss_victory_sheet")), "defeat": _path(cache.get("boss_defeat_sheet"))}
		# Exercise the actual draw-context cache synchronization, then the actual
		# stage renderer's sheet selector. The reverse queue may poison shared keys;
		# this verifies whether that poison reaches a rendered result frame.
		var actor: Dictionary = actor_builder.build({"current_stage": 1,
			"selected_character_type": "smasher", "stage1_boss_variant": owner.stage1_boss_variant,
			"textures": cache}, {"battle_resources": _resources, "scoreboard_state": _scoreboard})
		var selection: Dictionary = sheet_selector._select_sheet(actor)
		var selected_path := _path(selection.get("texture"))
		var expected_path := expected_defeat if side == "player" else expected_victory
		if variant == "gaksi" and side == "boss":
			expected_path = Resources.GAKSITAL_BOSS_VICTORY_REACTION_PATH
		_expect(selected_path == expected_path, "%s/%s renderer must select this boss's result sheet" % [variant, side])
		if variant == "gaksi":
			_expect(str(selection.get("anchor", "")) == "gaksital" and str(selection.get("key", "")) == ("defeat" if side == "player" else "victory"), "gaksi results must play the mask dancer's high-frame reactions")
		else:
			_expect(int(selection.get("grid_cols", 0)) == 3 and int(selection.get("frame_count", 0)) == 8, "variant result grid must be 3 columns / 8 frames")
		_expect(_path(actor.get("boss_victory_sheet")) == expected_victory and _path(actor.get("boss_defeat_sheet")) == expected_defeat, "draw must restore both variant cache keys")
		var row := {"variant": variant, "side": side, "threaded": receipt.get("threaded_requests"),
			"jobs": receipt.get("jobs", []).size(), "pre_draw_paths": pre_draw_paths,
			"drawn_path": selected_path, "grid_cols": selection.get("grid_cols"),
			"frame_count": selection.get("frame_count"), "receipt": receipt}
		_receipts.append(row)
		_cases.append({"variant": variant, "side": side, "actor": actor})
		print("[P2VariantSeal] " + JSON.stringify(row))
	_verify_continue_portal(variant)
	owner.queue_free()
	await process_frame

# The continue screen reads boss_victory_sheet from this cache. Pododaejang's
# sheet is his 3x3 jump, so it must play whole cells on its declared grid; the
# Stage 1 4x2 cut splits his body down the middle.
func _verify_continue_portal(variant: String) -> void:
	var registry := ModuleRegistry.new()
	registry.resources = _resources
	var texture: Texture2D = ContinueScene._get_cached_boss_victory_texture(registry)
	_expect(texture != null, variant + " continue screen must find the cached victory sheet")
	if texture == null:
		return
	var image := Image.load_from_file(ProjectSettings.globalize_path(_path(texture)))
	_expect(image != null and not image.is_empty() and Vector2(image.get_size()) == texture.get_size(), variant + " continue sheet source must match the drawn texture")
	if image == null or image.is_empty():
		return
	var declared := ContinueScene.get_boss_victory_declared_grid(texture)
	_expect(declared == (Vector3i(3, 3, 8) if variant == "podo" else Vector3i.ZERO), variant + " continue sheet must declare its own grid only when it is not a 4x2 portal")
	var split_frames := 0
	var stage_grid_split_frames := 0
	for frame in range(8):
		var rect := ContinueScene.get_boss_victory_source_rect(texture, 1, frame)
		if variant == "podo":
			_expect(rect == Rect2(Vector2(frame % 3, floori(frame / 3.0)) * 256.0, Vector2(256.0, 256.0)), "podo continue frame %d must be his jump cell %d" % [frame, frame])
		_expect(_body_alpha(image, rect) > 1000, "%s continue frame %d must show a body" % [variant, frame])
		split_frames += int(_side_edge_alpha(image, rect) > 0)
		stage_grid_split_frames += int(_side_edge_alpha(image, ContinueProjection.get_boss_victory_source_rect(texture.get_size(), 1, frame)) > 0)
	_expect(split_frames == 0, "%s continue frames must not cut through the body (%d split)" % [variant, split_frames])
	if variant == "podo":
		_expect(ContinueScene.get_boss_victory_source_rect(texture, 1, 8) == ContinueScene.get_boss_victory_source_rect(texture, 1, 0), "podo continue loop must skip the empty ninth cell")
		_expect(stage_grid_split_frames > 0, "the Stage 1 4x2 cut through his 3x3 jump must be visible to the split check")

func _side_edge_alpha(image: Image, rect: Rect2) -> int:
	var count := 0
	var left := int(rect.position.x)
	var right := int(rect.end.x) - 1
	for y in range(int(rect.position.y), int(rect.end.y)):
		count += int(image.get_pixel(left, y).a > 0.035) + int(image.get_pixel(right, y).a > 0.035)
	return count

func _body_alpha(image: Image, rect: Rect2) -> int:
	var count := 0
	for y in range(int(rect.position.y), int(rect.end.y), 2):
		for x in range(int(rect.position.x), int(rect.end.x), 2):
			count += int(image.get_pixel(x, y).a > 0.035)
	return count

func _path(value: Variant) -> String:
	return (value as Texture2D).resource_path if value is Texture2D else ""

func _expect(condition: bool, message: String) -> void:
	if not condition: _failures.append(message)
