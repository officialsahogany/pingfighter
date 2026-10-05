extends SceneTree

# 초식 툴팁 재작업 봉인(사용자 2026-10-05 "지금 초식 툴팁 너무 허접하지않나" → "한번에" → 미리보기 인물 "실제 전투 스프라이트"
# → 틀 "A 안").
#
#  1. 예열 소유자: battle_resources 핵심 텍스처 목록이 크롬 아틀라스를 읽고, 아틀라스 파일이 있고, 조각 rect 가 그림 안이다(GRT-004).
#  2. 크롬이 캐시에 없으면 예전 배치(폭 300×배율)와 같고, 있으면 틀 두께만큼만 바깥으로 커진다(안쪽 줄바꿈 불변).
#  3. 미리보기 배율: 툴팁이 미리보기 창에 툴팁 배율을 넘긴다(옛 결함 = 창만 커지고 그림은 1배). 창은 그림 틀 안쪽 구멍이다.
#  4. 미리보기 렌더러는 모든 효과 종류를 배율 변환 아래 그리고 변환을 항등으로 되돌린다. 시계 고정이 먹는다.
#  5. 인물 = 예열된 실제 전투 시트 한 칸. 캐시에 없으면 그리지 않고(빈 사전) 옛 도식으로 돌아간다. 발밑·칸·자세 대체 규칙.
#  6. 한미량·호란 기준점(공 띄우는 머리 위, 뿔피리 끝, 겨눈 손)이 실제 시트 좌표에서 나온다.
#  7. 호버 중 매 프레임 StyleBoxFlat 할당이 없다(툴팁·미리보기 둘 다 한 상자를 고쳐 쓴다).
#  8. 미리보기 잘라내기(리뷰 P2 2026-10-05: 확대한 장면이 창틀·툴팁 밖으로 샜다): 장면은 툴팁 캔버스가 아니라 창 안쪽 구멍으로
#     잘린 자식에 그려진다. 자식이 붙기 전 첫 프레임은 장면을 그리지 않는다. 툴팁을 그리지 않은 부모 그리기 뒤에는 숨는다.
#     부모가 _draw() 대신 먼저 연결한 draw 신호 처리기로 그려도(신호 순서가 반대) 같다.
#     실제 픽셀 유출 0 은 실창 검사 tools/run_skill_tooltip_preview_clip_pixel_qa.ps1(반증 -NoClip)이 본다.

const TooltipRenderer := preload("res://scripts/hud/smasher_skill_orb_tooltip_renderer.gd")
const PreviewRenderer := preload("res://scripts/hud/skill_orb_tooltip_effect_preview_renderer.gd")
const PreviewClipHost := preload("res://scripts/hud/skill_orb_tooltip_preview_clip_host.gd")
const ActorSprites := preload("res://scripts/hud/skill_orb_tooltip_preview_actor_sprites.gd")
const SkillTooltipChrome := preload("res://scripts/hud/skill_tooltip_chrome.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const BattleResources := preload("res://scripts/resources/battle_resources.gd")
const ViperSkillConfig := preload("res://scripts/characters/viper_skill_config.gd")
const SmasherSkillConfig := preload("res://scripts/characters/smasher_skill_config.gd")
const CommandoSkillConfig := preload("res://scripts/characters/commando_skill_config.gd")
const CommonSkillCatalog := preload("res://scripts/characters/common_skill_catalog.gd")

const SCALE := 2.88
const TOOLTIP_PADDING_BASE := 12.0
const VIEW := Vector2(3840.0, 2160.0)


class DrawProbe:
	extends Node2D

	var job: Callable = Callable()

	func _draw() -> void:
		if job.is_valid():
			job.call(self)


# draw 신호에 먼저 연결한 처리기로 그리는 캔버스(잘라내기 자식의 신호 연결보다 앞선다).
class SignalDrawProbe:
	extends Node2D

	var job: Callable = Callable()

	func _init() -> void:
		draw.connect(_on_draw)

	func _on_draw() -> void:
		if job.is_valid():
			job.call(self)


class RecordingPreview:
	extends RefCounted

	var calls: Array = []
	var actor := ""

	func set_actor_character(character: String) -> void:
		actor = character

	func draw_in_window(canvas: CanvasItem, window_rect: Rect2, effect_type: String, _color: Color, scale_factor: float) -> void:
		calls.append({"rect": window_rect, "type": effect_type, "scale": scale_factor, "canvas": canvas})


var _failures: Array[String] = []
var _probe: DrawProbe = null


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_probe = DrawProbe.new()
	root.add_child(_probe)
	_prewarm_owner_leg()
	await _layout_and_scale_leg()
	await _preview_family_leg()
	await _actor_sprite_leg()
	await _anchor_leg()
	await _stylebox_reuse_leg()
	await _preview_clip_leg()
	_clear_cache()
	_probe.queue_free()
	await process_frame
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("skill_tooltip_chrome_preview_rework_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _draw_once(job: Callable) -> void:
	_probe.job = job
	_probe.queue_redraw()
	await process_frame
	await process_frame
	_probe.job = Callable()


func _cache_atlas() -> bool:
	var image := Image.load_from_file(ProjectSettings.globalize_path(SkillTooltipChrome.ATLAS_PATH))
	if image == null or image.is_empty():
		return false
	ProjectResourceLoader.store_texture(SkillTooltipChrome.ATLAS_PATH, ImageTexture.create_from_image(image))
	return true


func _cache_fake_sheet(path: String, size: Vector2i) -> void:
	var image := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.6, 0.4, 0.9, 1.0))
	ProjectResourceLoader.store_texture(path, ImageTexture.create_from_image(image))


func _clear_cache() -> void:
	ProjectResourceLoader.evict_cached_texture(SkillTooltipChrome.ATLAS_PATH)
	for path in ActorSprites.get_all_sheet_paths():
		ProjectResourceLoader.evict_cached_texture(path)


func _prewarm_owner_leg() -> void:
	var resources: Object = BattleResources.new()
	var found := false
	for spec_value in resources.call("_get_core_texture_specs"):
		var spec: Dictionary = spec_value
		if str(spec.get("path", "")) == SkillTooltipChrome.ATLAS_PATH:
			found = true
			_expect(bool(spec.get("prefer_imported", false)), "prewarm: chrome atlas spec prefers the imported (BPTC) texture")
	_expect(found, "prewarm: battle_resources core texture specs read the skill tooltip chrome atlas")
	_expect(FileAccess.file_exists(SkillTooltipChrome.ATLAS_PATH), "prewarm: the reserved atlas path exists (GRT-004)")
	var image := Image.load_from_file(ProjectSettings.globalize_path(SkillTooltipChrome.ATLAS_PATH))
	_expect(image != null and not image.is_empty(), "prewarm: atlas decodes")
	if image == null or image.is_empty():
		return
	var bounds := Rect2(Vector2.ZERO, Vector2(image.get_width(), image.get_height()))
	for piece_id in SkillTooltipChrome.PIECES.keys():
		var rect: Rect2 = (SkillTooltipChrome.PIECES[piece_id] as Dictionary).get("rect", Rect2())
		_expect(rect.size.x > 0.0 and bounds.encloses(rect), "prewarm: piece %s rect %s lies inside the %s atlas" % [piece_id, rect, bounds.size])
		var center := Vector2i(int(rect.get_center().x), int(rect.get_center().y))
		_expect(image.get_pixelv(center).a > 0.0 or piece_id == "preview_window", "prewarm: piece %s centre is painted" % piece_id)


func _hover_context(character: String) -> Dictionary:
	return {
		"scale_factor": SCALE,
		"view_size": VIEW,
		"game_offset": Vector2(400.0, 0.0),
		"mouse_pos": Vector2(0.0, VIEW.y * 0.5),
		"selected_character_type": character,
		"special_gauge": 200.0,
		"skill_state": null,
		"runtime_perk_state": null,
		"nimbus_ride": {},
	}


func _layout_and_scale_leg() -> void:
	_clear_cache()
	var renderer: Object = TooltipRenderer.new()
	var skill_data: Dictionary = (ViperSkillConfig.SKILL_DATA["marshal_kick"] as Dictionary).duplicate(true)
	var context := _hover_context("viper")
	var plain: Dictionary = renderer.call("_build_tooltip_metrics", context, skill_data)
	_expect(is_equal_approx(float(plain.get("tooltip_width", 0.0)), 300.0 * SCALE), "layout: without the atlas the tooltip keeps the old 300 x scale width (%.1f)" % float(plain.get("tooltip_width", 0.0)))
	_expect(not SkillTooltipChrome.is_ready() and is_zero_approx(SkillTooltipChrome.get_header_outset_base()), "layout: chrome is not ready and the header plate is not widened before prewarm")
	var recorder := RecordingPreview.new()
	renderer.set("effect_preview_renderer", recorder)
	# 첫 그리기는 미리보기 잘라내기 자식을 붙이기만 한다(항목 8). 두 번째부터 장면이 그려진다.
	await _draw_once(func(canvas: CanvasItem) -> void: renderer.call("_draw_tooltip", canvas, context, skill_data))
	recorder.calls.clear()
	await _draw_once(func(canvas: CanvasItem) -> void: renderer.call("_draw_tooltip", canvas, context, skill_data))
	_expect(recorder.calls.size() == 1, "scale: the fallback tooltip draws its preview once through draw_in_window (calls=%d)" % recorder.calls.size())
	if recorder.calls.size() == 1:
		var call_data: Dictionary = recorder.calls[0]
		_expect(is_equal_approx(float(call_data.get("scale", 0.0)), SCALE), "scale: the preview window receives the tooltip scale %.2f (got %.2f)" % [SCALE, float(call_data.get("scale", 0.0))])
		_expect(str(call_data.get("type", "")) == "wall_dive_purple", "scale: the preview draws the skill's effect type")
	_expect(recorder.actor == "viper", "scale: the preview learns the selected character for actor sprites (got %s)" % recorder.actor)

	_expect(_cache_atlas(), "layout: the atlas can be cached for the chrome leg")
	_expect(SkillTooltipChrome.is_ready(), "layout: chrome is ready once the atlas is cached")
	var framed: Dictionary = renderer.call("_build_tooltip_metrics", context, skill_data)
	var inset: Vector4 = SkillTooltipChrome.FRAME_INSET_BASE * SCALE
	_expect(is_equal_approx(float(framed.get("tooltip_width", 0.0)), 300.0 * SCALE + inset.x + inset.z), "layout: the framed tooltip grows only by the frame inset width")
	_expect(is_equal_approx(float(framed.get("tooltip_height", 0.0)), float(plain.get("tooltip_height", 0.0)) + inset.y + inset.w), "layout: the framed tooltip grows only by the frame inset height")
	_expect((framed.get("desc_lines", []) as Array).size() == (plain.get("desc_lines", []) as Array).size(), "layout: description wrapping is unchanged by the frame")
	recorder.calls.clear()
	await _draw_once(func(canvas: CanvasItem) -> void: renderer.call("_draw_tooltip", canvas, context, skill_data))
	if recorder.calls.size() == 1:
		var window_rect: Rect2 = recorder.calls[0].get("rect", Rect2())
		var tooltip_pos: Vector2 = renderer.call("_get_tooltip_position", context, float(framed.get("tooltip_width", 0.0)), float(framed.get("tooltip_height", 0.0)), SCALE)
		var tooltip_rect := Rect2(tooltip_pos, Vector2(float(framed.get("tooltip_width", 0.0)), float(framed.get("tooltip_height", 0.0))))
		_expect(tooltip_rect.encloses(window_rect), "scale: the framed preview window sits inside the tooltip")
		var full_window_width: float = (300.0 - TOOLTIP_PADDING_BASE * 2.0) * SCALE
		_expect(window_rect.size.x < full_window_width and window_rect.size.x > full_window_width * 0.85, "scale: the preview draws inside the brass window hole, not over the rim (w=%.1f of %.1f)" % [window_rect.size.x, full_window_width])
	else:
		_failures.append("scale: framed tooltip did not call draw_in_window exactly once")


func _preview_family_leg() -> void:
	_clear_cache()
	var preview: Object = PreviewRenderer.new()
	preview.set("preview_time_override_ms", 4321)
	_expect(int(preview.call("_now_ms")) == 4321, "preview: the clock override is honoured")
	var types: Array[String] = []
	for data_map in [SmasherSkillConfig.SKILL_DATA, ViperSkillConfig.SKILL_DATA, CommandoSkillConfig.SKILL_DATA]:
		for skill_name in (data_map as Dictionary).keys():
			var effect_type := str(((data_map as Dictionary)[skill_name] as Dictionary).get("effect_type", ""))
			if not effect_type.is_empty() and not types.has(effect_type):
				types.append(effect_type)
	types.append("odins_eye_dark_swamp")
	var vision_types := 0
	var constants: Dictionary = (CommonSkillCatalog as Script).get_script_constant_map()
	for constant_name in constants.keys():
		if not str(constant_name).ends_with("_ID") or str(constant_name).ends_with("_UNLOCK_ID"):
			continue
		var data: Dictionary = CommonSkillCatalog.get_skill_data(str(constants[constant_name]))
		var vision_type := str(data.get("effect_type", ""))
		if str(data.get("name", "")) == str(constants[constant_name]) and bool(data.get("vision_chosik", false)) and not vision_type.is_empty() and not types.has(vision_type):
			types.append(vision_type)
			vision_types += 1
	_expect(vision_types >= 5, "preview: the family sweep reads every vision chosik preview from the common catalog (%d)" % vision_types)
	_expect(types.size() >= 35, "preview: the family sweep covers every configured effect type (%d)" % types.size())
	var window := Rect2(Vector2(200.0, 300.0), Vector2(260.0, 90.0) * SCALE)
	for phase_ms in [0, 700, 1400, 2100, 2900]:
		preview.set("preview_time_override_ms", 10000 + phase_ms)
		await _draw_once(func(canvas: CanvasItem) -> void:
			for effect_type in types:
				preview.call("draw_in_window", canvas, window, effect_type, Color(0.6, 0.4, 0.9), SCALE)
		)
	_expect(is_equal_approx(float(preview.get("_xf_scale")), 1.0) and Vector2(preview.get("_xf_origin")) == Vector2.ZERO, "preview: draw_in_window restores the identity draw transform")
	_cache_atlas()
	for path in ActorSprites.get_all_sheet_paths():
		_cache_fake_sheet(path, Vector2i(640, 640))
	preview.set("actor_character", "commando")
	await _draw_once(func(canvas: CanvasItem) -> void:
		for effect_type in types:
			preview.call("draw_in_window", canvas, window, effect_type, Color(0.6, 0.4, 0.9), SCALE)
	)
	_expect(is_equal_approx(float(preview.get("_xf_scale")), 1.0), "preview: the sprite + chrome sweep also restores the transform")
	_clear_cache()


func _actor_sprite_leg() -> void:
	_clear_cache()
	var actors: Object = ActorSprites.new()
	var results := {}
	await _draw_once(func(canvas: CanvasItem) -> void:
		results["cold"] = actors.call("draw_actor", canvas, "viper", "wall_left", Vector2(100.0, 200.0), {})
	)
	_expect((results.get("cold", {}) as Dictionary).is_empty(), "actor: an un-prewarmed sheet draws nothing (caller falls back to the procedural figure)")
	var wall_spec: Dictionary = ActorSprites.get_pose_spec("viper", "wall_left")
	_cache_fake_sheet(str(wall_spec.get("path", "")), Vector2i(640, 320))
	await _draw_once(func(canvas: CanvasItem) -> void:
		results["warm"] = actors.call("draw_actor", canvas, "viper", "wall_left", Vector2(100.0, 200.0), {"progress": 0.99})
		results["missing_pose"] = actors.call("draw_actor", canvas, "viper", "no_such_pose", Vector2(100.0, 200.0), {})
	)
	var warm: Dictionary = results.get("warm", {})
	_expect(not warm.is_empty(), "actor: a prewarmed sheet draws")
	if not warm.is_empty():
		var scale: float = ActorSprites.get_character_scale("viper")
		var anchor: Vector2 = wall_spec.get("anchor", Vector2.ZERO)
		_expect(Vector2(warm.get("cell_origin", Vector2.ZERO)).is_equal_approx(Vector2(100.0, 200.0) - anchor * scale), "actor: the cell is placed so the pose anchor lands on the feet")
		_expect(int(warm.get("frame", -1)) == int(wall_spec.get("frames", 8)) - 1, "actor: progress 0.99 picks the last frame of a one-shot pose")
		_expect(float(warm.get("top", 0.0)) < 200.0 - 30.0, "actor: the body top is above the feet by roughly the body height")
	_expect((results.get("missing_pose", {}) as Dictionary).is_empty(), "actor: an unknown pose falls back to idle, which is not cached here -> nothing drawn")
	_expect(str(ActorSprites.get_pose_spec("viper", "no_such_pose").get("path", "")) == str(ActorSprites.get_pose_spec("viper", "idle").get("path", "")), "actor: unknown poses resolve to the idle spec")
	for path in ActorSprites.get_all_sheet_paths():
		_expect(FileAccess.file_exists(path), "actor: pose sheet %s exists" % path)
	_clear_cache()


func _anchor_leg() -> void:
	_clear_cache()
	var preview: Object = PreviewRenderer.new()
	var results := {}
	await _draw_once(func(canvas: CanvasItem) -> void:
		results["smasher_cold"] = preview.call("_draw_smasher_mini_character", canvas, 100.0, 200.0, {"block": 4.0})
		results["commando_cold"] = preview.call("_draw_commando_mini_character", canvas, 100.0, 200.0, {"pose": "horn"})
	)
	_expect(not (results.get("smasher_cold", {}) as Dictionary).has("sprite"), "anchor: without sheets Han Mi-ryang falls back to the procedural figure")
	_expect(is_equal_approx(float(preview.call("_smasher_char_top", 200.0)), 182.0), "anchor: without sheets the ball launch height stays at the old figure (feet - 18)")
	for path in ActorSprites.get_all_sheet_paths():
		_cache_fake_sheet(path, Vector2i(640, 640))
	await _draw_once(func(canvas: CanvasItem) -> void:
		results["smasher"] = preview.call("_draw_smasher_mini_character", canvas, 100.0, 200.0, {"block": 4.0, "direction": -1, "swing_ratio": 0.5})
		results["horn"] = preview.call("_draw_commando_mini_character", canvas, 100.0, 200.0, {"pose": "horn"})
		results["fire"] = preview.call("_draw_commando_mini_character", canvas, 100.0, 200.0, {"pose": "fire"})
	)
	var smasher: Dictionary = results.get("smasher", {})
	_expect(bool(smasher.get("sprite", false)), "anchor: with sheets Han Mi-ryang is the real sprite")
	var paddle: Dictionary = smasher.get("paddle_pos", {})
	_expect(is_equal_approx(Vector2(paddle.get("center", Vector2.ZERO)).y, float(smasher.get("char_top", 0.0)) + 4.0), "anchor: the ball launches from just above her head")
	var idle_spec: Dictionary = ActorSprites.get_pose_spec("smasher", "idle")
	var expected_top: float = 200.0 - (Vector2(idle_spec.get("anchor", Vector2.ZERO)).y - float(idle_spec.get("top", 0.0))) * ActorSprites.get_character_scale("smasher")
	_expect(is_equal_approx(float(preview.call("_smasher_char_top", 200.0)), expected_top), "anchor: scenes that hard-coded feet-18 now launch from the sprite top (%.1f)" % expected_top)
	var horn: Dictionary = results.get("horn", {})
	var horn_spec: Dictionary = ActorSprites.get_pose_spec("commando", "horn")
	var horn_scale: float = ActorSprites.get_character_scale("commando")
	var expected_bell: Vector2 = Vector2(100.0, 200.0) - Vector2(horn_spec.get("anchor", Vector2.ZERO)) * horn_scale + ActorSprites.COMMANDO_HORN_BELL_CELL * horn_scale
	_expect(Vector2(horn.get("horn_bell", Vector2.ZERO)).is_equal_approx(expected_bell), "anchor: the horn blast starts at Horan's real horn bell")
	var fire: Dictionary = results.get("fire", {})
	_expect(fire.has("hand") and Vector2(fire.get("hand", Vector2.ZERO)).x > 100.0, "anchor: the aimed gun sits in Horan's forward (right) hand")
	_clear_cache()


func _stylebox_reuse_leg() -> void:
	var renderer: Object = TooltipRenderer.new()
	var skill_data: Dictionary = (SmasherSkillConfig.SKILL_DATA["drive"] as Dictionary).duplicate(true)
	var context := _hover_context("smasher")
	await _draw_once(func(canvas: CanvasItem) -> void: renderer.call("_draw_tooltip", canvas, context, skill_data))
	var first: Variant = renderer.get("_panel_style")
	await _draw_once(func(canvas: CanvasItem) -> void: renderer.call("_draw_tooltip", canvas, context, skill_data))
	var second: Variant = renderer.get("_panel_style")
	_expect(first != null and first == second, "stylebox: the tooltip reuses one StyleBoxFlat across frames")
	var primitives: Object = (renderer.get("effect_preview_renderer") as Object).get("_draw_primitives")
	var seen := []
	await _draw_once(func(canvas: CanvasItem) -> void:
		for i in range(2):
			primitives.call("draw_panel", canvas, Rect2(10.0, 10.0, 40.0, 20.0), Color(0.1, 0.1, 0.1), Color(0.7, 0.6, 0.3), 1.0, 3.0)
			seen.append(primitives.get("_panel_style"))
	)
	await _draw_once(func(canvas: CanvasItem) -> void:
		primitives.call("draw_panel", canvas, Rect2(10.0, 10.0, 40.0, 20.0), Color(0.1, 0.1, 0.1), Color(0.7, 0.6, 0.3), 1.0, 3.0)
		seen.append(primitives.get("_panel_style"))
	)
	_expect(seen.size() == 3 and seen[0] != null and seen[0] == seen[1] and seen[1] == seen[2], "stylebox: preview primitives reuse one StyleBoxFlat across calls and frames")


func _preview_clip_leg() -> void:
	_clear_cache()
	_expect(_cache_atlas(), "clip: the atlas can be cached for the framed window")
	var canvas := DrawProbe.new()
	root.add_child(canvas)
	var renderer: Object = TooltipRenderer.new()
	var recorder := RecordingPreview.new()
	renderer.set("effect_preview_renderer", recorder)
	var skill_data: Dictionary = (CommandoSkillConfig.SKILL_DATA[CommandoSkillConfig.SKILL_DATA.keys()[0]] as Dictionary).duplicate(true)
	var context := _hover_context("commando")
	var draw_tooltip := func(target: CanvasItem) -> void: renderer.call("_draw_tooltip", target, context, skill_data)
	await _draw_canvas(canvas, draw_tooltip)
	var host := canvas.get_node_or_null(NodePath(PreviewClipHost.NODE_NAME)) as Node2D
	_expect(recorder.calls.is_empty(), "clip: the first frame draws no scene while the clip child is not attached yet (calls=%d)" % recorder.calls.size())
	_expect(host != null and host.is_inside_tree(), "clip: the tooltip attaches one clip child to its canvas")
	if host == null:
		canvas.queue_free()
		await process_frame
		return
	_expect(not host.visible, "clip: the child stays hidden until a tooltip shows a preview")
	await _draw_canvas(canvas, draw_tooltip)
	await _draw_canvas(canvas, draw_tooltip)
	var hosts := 0
	for child in canvas.get_children():
		if child is PreviewClipHost:
			hosts += 1
	_expect(hosts == 1, "clip: repeated tooltip frames reuse a single clip child (%d)" % hosts)
	_expect(recorder.calls.size() == 2, "clip: each tooltip frame draws the scene once (calls=%d)" % recorder.calls.size())
	if not recorder.calls.is_empty():
		var last: Dictionary = recorder.calls[recorder.calls.size() - 1]
		_expect(last.get("canvas", null) == host, "clip: the scene draws on the clipped child, not on the tooltip canvas")
		var clip_rect: Rect2 = host.get("clip_rect")
		_expect(Rect2(last.get("rect", Rect2())).is_equal_approx(clip_rect), "clip: the clip rect is the window the scene is laid out in")
		var framed: Dictionary = renderer.call("_build_tooltip_metrics", context, skill_data)
		var tooltip_pos: Vector2 = renderer.call("_get_tooltip_position", context, float(framed.get("tooltip_width", 0.0)), float(framed.get("tooltip_height", 0.0)), SCALE)
		var tooltip_rect := Rect2(tooltip_pos, Vector2(float(framed.get("tooltip_width", 0.0)), float(framed.get("tooltip_height", 0.0))))
		_expect(clip_rect.size.x > 0.0 and tooltip_rect.encloses(clip_rect), "clip: the clip rect lies inside the tooltip")
		_expect(is_equal_approx(float(last.get("scale", 0.0)), SCALE), "clip: the clipped scene still receives the tooltip scale")
	_expect(host.visible and bool(host.call("is_shown_for_tests")), "clip: the child is visible while the tooltip draws")
	await _draw_canvas(canvas, func(_target: CanvasItem) -> void: pass)
	_expect(not host.visible and not bool(host.call("is_shown_for_tests")), "clip: a canvas frame without the tooltip hides the clipped scene the same frame")
	recorder.calls.clear()
	await _draw_canvas(canvas, draw_tooltip)
	_expect(host.visible and recorder.calls.size() == 1, "clip: the scene comes back when the tooltip draws again")
	canvas.queue_free()
	await process_frame

	var signal_canvas := SignalDrawProbe.new()
	root.add_child(signal_canvas)
	recorder.calls.clear()
	await _draw_canvas(signal_canvas, draw_tooltip)
	await _draw_canvas(signal_canvas, draw_tooltip)
	var signal_host := signal_canvas.get_node_or_null(NodePath(PreviewClipHost.NODE_NAME)) as Node2D
	_expect(signal_host != null and signal_host.visible and recorder.calls.size() == 1, "clip: a canvas drawing from an earlier draw-signal handler keeps the scene visible (calls=%d)" % recorder.calls.size())
	await _draw_canvas(signal_canvas, func(_target: CanvasItem) -> void: pass)
	_expect(signal_host != null and not signal_host.visible, "clip: that canvas also hides the scene on a frame without the tooltip")
	signal_canvas.queue_free()
	await process_frame
	_clear_cache()


func _draw_canvas(canvas: Node2D, job: Callable) -> void:
	canvas.set("job", job)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	canvas.set("job", Callable())
