extends SceneTree

# 기획서 결정 1 '분노 표시(보스 오라)' 실창 확인: 실제 스테이지 액터 렌더러(배경+보스)를 게임 배율로 그려
# 평시와 분노 전투(두 시각)를 보스별로 나란히 잘라 한 장의 검토판으로 저장한다.

const Pieces := preload("res://scripts/hud/ember_presentation_texture_cache.gd")
const Stage1 := preload("res://scripts/stages/stage1/stage1_actor_renderer.gd")
const Stage2 := preload("res://scripts/stages/stage2/stage2_actor_renderer.gd")
const Stage3 := preload("res://scripts/stages/stage3/stage3_actor_renderer.gd")
const Stage4 := preload("res://scripts/stages/stage4/stage4_actor_renderer.gd")
const Stage5 := preload("res://scripts/stages/stage5/stage5_hongryun_actor_renderer.gd")
const Stage6 := preload("res://scripts/stages/stage6/stage6_tetriser_actor_renderer.gd")
const Stage7 := preload("res://scripts/stages/stage7/stage7_akamu_actor_renderer.gd")
const Stage8 := preload("res://scripts/stages/stage8/stage8_minotaur_actor_renderer.gd")
const TestSupport := preload("res://tests/fb25_e3_boss_soul_ascension_smoke.gd")

const SIZE := Vector2i(2020, 1246)
const FIELD_SCALE := 1.6
const OFFSET := Vector2(402, 40)
const BOSS_POS := Vector2(330, 60)
const CROP := Vector2(420, 420)
const OUTPUT := "res://.godot/codex_captures/boss_enraged_aura"
const CASES := [
	{"id": "S1_podo", "stage": 1, "stage1_variant": "podo"},
	{"id": "S1_dalji", "stage": 1, "stage1_variant": "dalji"},
	{"id": "S2_arachne", "stage": 2, "variant": "arachne"},
	{"id": "S3_alice", "stage": 3, "variant": "alice"},
	{"id": "S4_biyeon", "stage": 4, "variant": "biyeon"},
	{"id": "S4_ure", "stage": 4, "variant": "ure"},
	{"id": "S5_hongryun", "stage": 5, "variant": "hongryun"},
	{"id": "S5_danhong", "stage": 5, "variant": "danhong"},
	{"id": "S5_mukhyeon", "stage": 5, "variant": "mukhyeon"},
	{"id": "S6_tetriser", "stage": 6, "variant": ""},
	{"id": "S7_akamu", "stage": 7, "variant": ""},
	{"id": "S8_minotaur", "stage": 8, "variant": ""},
]


class Canvas:
	extends Node2D
	var actor: Object
	var context: Dictionary = {}
	func request_battle_redraw() -> void:
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(SIZE)), Color(0.015, 0.018, 0.022))
		draw_set_transform(OFFSET, 0.0, Vector2.ONE * FIELD_SCALE)
		if actor.has_method("draw"):
			actor.draw(self, context)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


func _init() -> void:
	call_deferred("run")


func run() -> void:
	Engine.max_fps = 60
	root.size = SIZE
	root.content_scale_size = SIZE
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	Pieces.prewarm()
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUTPUT))
	var rows: Array = []
	for spec: Dictionary in CASES:
		var row: Array = await capture_case(spec)
		if row.size() == 3:
			rows.append(row)
			print("AURA_CASE id=%s ok" % str(spec.get("id", "")))
		else:
			print("AURA_CASE id=%s skipped" % str(spec.get("id", "")))
	var board := Image.create(int(CROP.x) * 3, int(CROP.y) * maxi(1, rows.size()), false, Image.FORMAT_RGBA8)
	board.fill(Color(0.02, 0.02, 0.03))
	for row_index in range(rows.size()):
		for col in range(3):
			var tile: Image = rows[row_index][col]
			board.blit_rect(tile, Rect2i(Vector2i.ZERO, tile.get_size()), Vector2i(col * int(CROP.x), row_index * int(CROP.y)))
	var board_path := ProjectSettings.globalize_path(OUTPUT + "/boss_enraged_aura_board.png")
	board.save_png(board_path)
	print("AURA_BOARD rows=%d path=%s" % [rows.size(), board_path])
	print("boss_enraged_aura_visual_qa: ok")
	quit(0)


func capture_case(spec: Dictionary) -> Array:
	var stage := int(spec.get("stage", 1))
	var actor: Object = _new_actor(stage)
	if actor == null:
		return []
	for key in ["player_renderer", "commando_firearm_renderer", "bird_event_renderer", "monk_event_renderer", "ponk_skill_renderer"]:
		if key in actor:
			actor.set(key, TestSupport.RendererFixture.new())
	if actor.has_method("prewarm_assets"):
		actor.prewarm_assets()
	for renderer_key in ["boss_renderer", "variant_boss_renderer", "biyeon_renderer", "ure_renderer", "danhong_renderer", "mukhyeon_renderer"]:
		if renderer_key in actor:
			var renderer: Object = actor.get(renderer_key)
			if renderer != null and renderer.has_method("prewarm_assets"):
				renderer.prewarm_assets()
	var canvas := Canvas.new()
	canvas.actor = actor
	canvas.context = {
		"current_stage": stage,
		"stage1_boss_variant": str(spec.get("stage1_variant", "dalji")),
		"stage_boss_variant": str(spec.get("variant", "")),
		"width": 760.0, "height": 750.0,
		"game_offset": OFFSET, "game_size": Vector2(760, 750) * FIELD_SCALE, "render_scale": FIELD_SCALE,
		"boss_pos": BOSS_POS, "boss_draw_pos": BOSS_POS, "boss_paddle_size": Vector2(100, 40),
		"boss_hitbox_height": 40.0,
		"current_msec": 1000, "stage4_moon_red_intensity": 0.0,
		"enraged_boss_active": false,
	}
	if str(spec.get("stage1_variant", "")) == "podo":
		canvas.context["boss_dash_active"] = true
		canvas.context["boss_dash_sheet"] = load("res://assets/sprites/stage1/pododaejang/pododaejang_boss_dash_8f_autosprite_v1_pro.png")
		canvas.context["boss_dash_frame"] = 1
	root.add_child(canvas)
	for _i in range(8):
		canvas.queue_redraw()
		await process_frame
	var tiles: Array = []
	tiles.append(await _grab(canvas))
	canvas.context["enraged_boss_active"] = true
	for _i in range(20):
		canvas.queue_redraw()
		await process_frame
	tiles.append(await _grab(canvas))
	for _i in range(23):
		canvas.queue_redraw()
		await process_frame
	tiles.append(await _grab(canvas))
	var id := str(spec.get("id", "case"))
	for index in range(tiles.size()):
		(tiles[index] as Image).save_png(ProjectSettings.globalize_path(OUTPUT + "/%s_%d.png" % [id, index]))
	canvas.queue_free()
	await process_frame
	return tiles


func _grab(canvas: Canvas) -> Image:
	canvas.queue_redraw()
	await process_frame
	await RenderingServer.frame_post_draw
	var frame: Image = root.get_texture().get_image()
	var center := OFFSET + (BOSS_POS + Vector2(50, 70)) * FIELD_SCALE
	var origin := Vector2i(int(center.x - CROP.x * 0.5), int(maxf(0.0, center.y - CROP.y * 0.42)))
	var rect := Rect2i(origin, Vector2i(CROP)).intersection(Rect2i(Vector2i.ZERO, frame.get_size()))
	var tile := Image.create(int(CROP.x), int(CROP.y), false, Image.FORMAT_RGBA8)
	tile.fill(Color(0.02, 0.02, 0.03))
	if frame.get_format() != Image.FORMAT_RGBA8:
		frame.convert(Image.FORMAT_RGBA8)
	tile.blit_rect(frame, rect, Vector2i.ZERO)
	return tile


func _new_actor(stage: int) -> Object:
	match stage:
		1: return Stage1.new()
		2: return Stage2.new()
		3: return Stage3.new()
		4: return Stage4.new()
		5: return Stage5.new()
		6: return Stage6.new()
		7: return Stage7.new()
		8: return Stage8.new()
	return null
