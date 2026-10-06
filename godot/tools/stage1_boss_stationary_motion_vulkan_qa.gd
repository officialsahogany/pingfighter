extends SceneTree

const Stage1BossActorRenderer := preload("res://scripts/stages/stage1/stage1_boss_actor_renderer.gd")
const Stage1PododaejangSkillRenderer := preload("res://scripts/stages/stage1/stage1_pododaejang_skill_renderer.gd")
const Stage1GaksitalFanThrowSkillState := preload("res://scripts/stages/stage1/stage1_gaksital_fan_throw_skill_state.gd")
const Stage1GaksitalFanWindSkillState := preload("res://scripts/stages/stage1/stage1_gaksital_fan_wind_skill_state.gd")
const Stage1PododaejangArrestRopeSkillState := preload("res://scripts/stages/stage1/stage1_pododaejang_arrest_rope_skill_state.gd")
const Stage1PododaejangPatrolGuardsSkillState := preload("res://scripts/stages/stage1/stage1_pododaejang_patrol_guards_skill_state.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleBossSpritePaths := preload("res://scripts/resources/battle_boss_sprite_paths.gd")

const VIEW_SIZE := Vector2i(1280, 750)
const GAME_OFFSET := Vector2(260.0, 0.0)
const PLAYFIELD_COLOR := Color("151b26")
const OUTPUT_DIR := "res://.godot/codex_captures/feedback22_ed_boss_stationary_motion"
const MODES := [
	"fan_throw",
	"fan_wind",
	"patrol_summon",
	"arrest_rope_throw",
]


class CaptureCanvas:
	extends Node2D

	var boss_renderer: Object = Stage1BossActorRenderer.new()
	var podo_renderer: Object = Stage1PododaejangSkillRenderer.new()
	var context: Dictionary = {}
	var title := ""
	var draw_count := 0

	func _draw() -> void:
		draw_count += 1
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color("0b0d13"), true)
		draw_rect(Rect2(GAME_OFFSET, Vector2(760.0, 750.0)), PLAYFIELD_COLOR, true)
		for x in range(0, 761, 95):
			draw_line(GAME_OFFSET + Vector2(float(x), 0.0), GAME_OFFSET + Vector2(float(x), 750.0), Color(0.24, 0.30, 0.40, 0.28), 1.0)
		for y in range(0, 751, 75):
			draw_line(GAME_OFFSET + Vector2(0.0, float(y)), GAME_OFFSET + Vector2(760.0, float(y)), Color(0.24, 0.30, 0.40, 0.28), 1.0)
		draw_set_transform(GAME_OFFSET)
		boss_renderer.draw(self, context, Vector2.ZERO)
		podo_renderer.draw(self, context)
		var player_pos: Vector2 = context.get("player_pos", Vector2(310.0, 650.0))
		var player_size: Vector2 = context.get("player_paddle_size", Vector2(140.0, 42.0))
		draw_rect(Rect2(player_pos, player_size), Color("5cd6ff"), true)
		draw_rect(Rect2(player_pos, player_size), Color("d8f7ff"), false, 3.0)
		draw_set_transform(Vector2.ZERO)
		draw_string(ThemeDB.fallback_font, Vector2(34.0, 58.0), "Feedback22 ED", HORIZONTAL_ALIGNMENT_LEFT, 190.0, 24, Color("f2cf73"))
		draw_string(ThemeDB.fallback_font, Vector2(34.0, 92.0), title, HORIZONTAL_ALIGNMENT_LEFT, 210.0, 19, Color("e8eef9"))
		draw_string(ThemeDB.fallback_font, Vector2(1040.0, 58.0), "WINDOWED", HORIZONTAL_ALIGNMENT_LEFT, 200.0, 20, Color("82e6b7"))
		draw_string(ThemeDB.fallback_font, Vector2(1040.0, 88.0), "VULKAN", HORIZONTAL_ALIGNMENT_LEFT, 200.0, 20, Color("82e6b7"))


class AlwaysReadyCooldown:
	extends RefCounted

	func consume_on_hit(_skill_id: String, _context: Dictionary, _deps: Dictionary) -> bool:
		return true


var _canvas: CaptureCanvas


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name().to_lower().contains("headless"):
		_fail("stationary motion QA requires a real window")
		return
	if RenderingServer.get_rendering_device() == null:
		_fail("stationary motion QA requires a Vulkan rendering device")
		return
	get_root().size = VIEW_SIZE
	var output_dir := ProjectSettings.globalize_path(OUTPUT_DIR)
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_fail("could not create the stationary motion capture directory")
		return
	_canvas = CaptureCanvas.new()
	get_root().add_child(_canvas)
	for mode_value in MODES:
		var mode := str(mode_value)
		var fixture := _build_fixture(mode)
		if fixture.is_empty():
			return
		_canvas.context = fixture.get("context", {})
		_canvas.title = str(fixture.get("title", mode))
		_canvas.queue_redraw()
		var previous_draw_count := _canvas.draw_count
		for _frame in range(8):
			await process_frame
		if _canvas.draw_count <= previous_draw_count:
			_fail("%s canvas did not draw" % mode)
			return
		var image := get_root().get_texture().get_image()
		if image == null or image.is_empty() or image.get_size() != VIEW_SIZE:
			_fail("%s did not produce an exact 1280x750 capture" % mode)
			return
		var actor_pixels := _count_actor_pixels(image)
		if actor_pixels < 240:
			_fail("%s capture does not contain a visible production boss clip" % mode)
			return
		var output_path := OUTPUT_DIR.path_join("%s.png" % mode)
		if image.save_png(output_path) != OK:
			_fail("could not save %s" % output_path)
			return
		print("[Stage1BossStationaryMotionVulkanQA] mode=%s actor_pixels=%d sha256=%s evidence=%s" % [
			mode,
			actor_pixels,
			FileAccess.get_sha256(ProjectSettings.globalize_path(output_path)),
			output_path,
		])
	print("stage1_boss_stationary_motion_vulkan_qa: ok")
	quit(0)


func _build_fixture(mode: String) -> Dictionary:
	var variant := "gaksi" if mode in ["fan_throw", "fan_wind"] else "podo"
	var context := _base_context(variant)
	match mode:
		"fan_throw":
			# Gaksital's high-frame renderer finds his sheets in the shared loader cache (stage entry makes
			# them resident in battle).
			var texture := _load_imported(BattleBossSpritePaths.GAKSITAL_BOSS_FAN_THROW_PATH)
			if texture == null:
				return {}
			var state := Stage1GaksitalFanThrowSkillState.new()
			if not state.activate(context):
				_fail("fan throw fixture did not activate")
				return {}
			state.update_and_collide(24.0, {}, context)
			context["boss_fan_throw_sheet"] = texture
			context.merge(state.get_draw_context(), true)
			return {"context": context, "title": "FAN THROW 0.8 s"}
		"fan_wind":
			var texture := _load_imported(BattleBossSpritePaths.GAKSITAL_BOSS_FAN_WIND_PATH)
			if texture == null:
				return {}
			var state := Stage1GaksitalFanWindSkillState.new()
			if not state.try_consume_boss_hit(context, {"stage1_gaksital_boss_skill_cooldown_state": AlwaysReadyCooldown.new()}):
				_fail("fan wind fixture did not activate")
				return {}
			state.update_and_collide(36.0, {}, context)
			context["boss_attack_sheet"] = texture
			context.merge(state.get_draw_context(), true)
			return {"context": context, "title": "FAN WIND 1.2 s"}
		"patrol_summon":
			var texture := _load_texture("res://assets/sprites/stage1/pododaejang/pododaejang_boss_attack_8f_autosprite_v1_pro.png")
			if texture == null:
				return {}
			var state := Stage1PododaejangPatrolGuardsSkillState.new()
			state.set_rng_seed_for_test(1)
			if not state.activate(context):
				_fail("patrol summon fixture did not activate")
				return {}
			state.update_and_collide(30.0, {}, context)
			context["boss_attack_sheet"] = texture
			context.merge(state.get_draw_context(), true)
			return {"context": context, "title": "PATROL SUMMON 1.0 s"}
		"arrest_rope_throw":
			var texture := _load_texture("res://assets/sprites/stage1/pododaejang/pododaejang_boss_attack_8f_autosprite_v1_pro.png")
			if texture == null:
				return {}
			var state := Stage1PododaejangArrestRopeSkillState.new()
			if not state.activate_for_test(context):
				_fail("arrest rope fixture did not activate")
				return {}
			state.update(30.0, context)
			context["boss_attack_sheet"] = texture
			context.merge(state.get_draw_context(), true)
			return {"context": context, "title": "ARREST ROPE 0.7 s"}
	_fail("unknown stationary motion mode: %s" % mode)
	return {}


func _base_context(variant: String) -> Dictionary:
	return {
		"current_stage": 1,
		"stage1_boss_variant": variant,
		"width": 760.0,
		"height": 750.0,
		"boss_pos": Vector2(330.0, 135.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
		"boss_hitbox_height": 40.0,
		"boss_sprite_draw_size": Vector2(172.8, 201.6),
		"boss_visual_center_y_offset": 54.0,
		"boss_health": 0.0,
		"boss_max_health": 0.0,
		"player_pos": Vector2(310.0, 650.0),
		"player_paddle_size": Vector2(140.0, 42.0),
		"ball_active": true,
		"ball_pos": Vector2(380.0, 420.0),
		"ball_vel": Vector2(3.0, -4.0),
		"ball_size": 28.6,
		"paddle_hologram_should_draw": true,
		"time_seconds": 2.4,
	}


func _load_imported(path: String) -> Texture2D:
	var texture := ProjectResourceLoader.load_imported_texture(path)
	if texture == null:
		_fail("production texture did not load: %s" % path)
	return texture


func _load_texture(path: String) -> Texture2D:
	var value: Variant = load(path)
	if value is Texture2D:
		return value as Texture2D
	_fail("production texture did not load: %s" % path)
	return null


func _count_actor_pixels(image: Image) -> int:
	var count := 0
	for y in range(80, 330):
		for x in range(500, 780):
			var pixel := image.get_pixel(x, y)
			if absf(pixel.r - PLAYFIELD_COLOR.r) + absf(pixel.g - PLAYFIELD_COLOR.g) + absf(pixel.b - PLAYFIELD_COLOR.b) > 0.22:
				count += 1
	return count


func _fail(message: String) -> void:
	push_error(message)
	quit(1)
