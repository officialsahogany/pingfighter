extends SceneTree

# 허실쌍투 실창 Vulkan 캡처. 획득(부산물 보유 상태) → 발동(프로덕션
# _release_pending_throw) → 2발 생성(컨트롤러 배열) → 아이콘(프로덕션 아이콘
# 렌더러) → 컷인 시트(프로덕션 GHOST_SMASHING 경로)를 한 프레임에 그린다.
# 드로우는 전부 프로덕션 드로어를 통과한다.

const ActiveItemThrowController := preload("res://scripts/items/active_item_throw_controller.gd")
const ActiveItemThrowRenderer := preload("res://scripts/items/active_item_throw_renderer.gd")
const PerkFusionSpectralTwinThrowState := preload("res://scripts/characters/perk_fusion_spectral_twin_throw_state.gd")
const PerkFusionByproductCatalog := preload("res://scripts/characters/perk_fusion_byproduct_catalog.gd")
const RuntimePerkIconRenderer := preload("res://scripts/hud/runtime_perk_icon_renderer.gd")
const RuntimePerkState := preload("res://scripts/characters/runtime_perk_state.gd")
const RuntimePerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const SkillCutinOverlayHost := preload("res://scripts/hud/skill_cutin_overlay_host.gd")
const KOREAN_UI_FONT: Font = preload("res://assets/fonts/NanumSquareB.ttf")

const VIEW_SIZE := Vector2i(760, 750)
const CAPTURE_PATH := "res://.tmp/spectral_twin_throw_live_qa.png"
const CUTIN_CAPTURE_PATH := "res://.tmp/spectral_twin_throw_cutin_qa.png"
const CUTIN_VIEW_SIZE := Vector2i(760, 430)
const DRIVEN_ITEMS: Array[String] = ["grenade", "flare", "molotov", "banana"]


class FakeAudio:
	extends RefCounted

	func play_throw() -> void:
		pass

	func play_banana_throw() -> void:
		pass

	func play_boomerang_loop() -> void:
		pass

	func stop_boomerang_loop() -> void:
		pass


class FakeRegistry:
	extends RefCounted

	var perk_state: Object = null
	var audio := FakeAudio.new()

	func get_instance(key: String) -> Object:
		if key == "runtime_perk_state":
			return perk_state
		if key == "game_audio":
			return audio
		return null


class FakeOwner:
	extends RefCounted

	var player_pos := Vector2(300.0, 680.0)
	var boss_pos := Vector2(330.0, 25.0)
	var ball_active := false
	var ball_pos := Vector2(-999.0, -999.0)
	var active_item_slots: Array = []


class ThrowProbe:
	extends Node2D

	var controller: Object = null
	var throw_renderer: Object = null
	var icon_renderer: Object = null
	var projectile_counts: Dictionary = {}
	var icon_drawn := false

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(VIEW_SIZE)), Color(0.035, 0.042, 0.068), true)
		draw_string(
			KOREAN_UI_FONT,
			Vector2(22.0, 36.0),
			"허실쌍투 실발동 캡처 · 발동 1회당 실체 1 + 허상 1",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			22,
			Color(0.96, 0.86, 0.58)
		)
		# 프로덕션 투척 드로어로 컨트롤러의 실제 배열을 그대로 그린다.
		throw_renderer.draw(
			self,
			controller.pending_throws,
			controller.grenades,
			controller.flares,
			controller.tear_gas_projectiles,
			controller.tear_gas_zones,
			controller.dynamites,
			controller.placed_dynamites,
			controller.molotovs,
			controller.molotov_fire_zones,
			controller.boomerangs,
			controller.banana_projectiles,
			controller.landed_bananas,
			controller.soap_projectiles,
			controller.landed_soaps,
			controller.boomerang_particles,
			controller.banana_particles,
			controller.soap_particles,
			controller.soap_foam_trails,
			controller.spider_mines,
			controller.spider_mine_particles,
			controller.dynamite_explosions,
			controller.explosion_zones,
			controller.flare_zones
		)
		var line_y := 84.0
		for item_name: String in DRIVEN_ITEMS:
			draw_string(
				KOREAN_UI_FONT,
				Vector2(22.0, line_y),
				"%s 투사체 %d발" % [item_name, int(projectile_counts.get(item_name, 0))],
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				17,
				Color(0.86, 0.92, 1.0)
			)
			line_y += 24.0
		# 프로덕션 아이콘 렌더러(애니메이션 시트 경로)로 상승무공 아이콘을 그린다.
		var large_rect := Rect2(Vector2(612.0, 78.0), Vector2(64.0, 64.0))
		var small_rect := Rect2(Vector2(690.0, 98.0), Vector2(24.0, 24.0))
		icon_drawn = (
			icon_renderer.draw_icon(self, PerkFusionSpectralTwinThrowState.BYPRODUCT_ID, large_rect, 1.0, true)
			and icon_renderer.draw_icon(self, PerkFusionSpectralTwinThrowState.BYPRODUCT_ID, small_rect, 1.0, true)
		)
		draw_string(
			KOREAN_UI_FONT,
			Vector2(596.0, 164.0),
			"허실쌍투 64/24px",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			14,
			Color(0.82, 0.78, 0.68)
		)


class CutinProbe:
	extends Node2D

	var sheet: Texture2D = null
	var sheet_drawn := false

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, Vector2(CUTIN_VIEW_SIZE)), Color(0.02, 0.02, 0.03), true)
		draw_string(
			KOREAN_UI_FONT,
			Vector2(20.0, 32.0),
			"프로덕션 컷인 시트 경로: GHOST_SMASHING_CUTIN_SHEET_PATH",
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			18,
			Color(0.92, 0.84, 0.62)
		)
		if sheet == null:
			sheet_drawn = false
			return
		var frame_height: float = float(sheet.get_height())
		var frame_width: float = frame_height
		var target := Rect2(Vector2(20.0, 52.0), Vector2(352.0, 352.0))
		draw_texture_rect_region(
			sheet,
			target,
			Rect2(Vector2.ZERO, Vector2(frame_width, frame_height))
		)
		draw_string(
			KOREAN_UI_FONT,
			Vector2(392.0, 84.0),
			"시트 %dx%d" % [sheet.get_width(), sheet.get_height()],
			HORIZONTAL_ALIGNMENT_LEFT,
			-1.0,
			16,
			Color(0.80, 0.86, 0.98)
		)
		sheet_drawn = true


var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# 획득: Fake 보유 플래그가 아니라 프로덕션 RuntimePerkState 의 합일 커밋으로
	# 실제 레코드를 만들고, 커밋 전/후의 보유 판정을 함께 남긴다.
	var perk_state: Object = RuntimePerkState.new()
	var perk_catalog: Object = RuntimePerkCatalog.new()
	perk_state.runtime_skill_levels.merge({
		"item_luck": int(perk_catalog.get_perk_data("item_luck").get("max_level", 0)),
		"common_bulk_up": int(perk_catalog.get_perk_data("common_bulk_up").get("max_level", 0)),
	}, true)
	var owned_before: bool = perk_state.has_perk_fusion_byproduct(
		PerkFusionSpectralTwinThrowState.BYPRODUCT_ID
	)
	var record: Dictionary = perk_state.commit_perk_fusion(
		["item_luck", "common_bulk_up"],
		{
			"outcome": "byproduct",
			"byproducts": [PerkFusionSpectralTwinThrowState.BYPRODUCT_ID],
		},
		perk_catalog
	)
	var owned_after: bool = perk_state.has_perk_fusion_byproduct(
		PerkFusionSpectralTwinThrowState.BYPRODUCT_ID
	)
	print("spectral_twin_throw live: acquire owned_before=%s committed=%s owned_after=%s" % [
		owned_before,
		not record.is_empty(),
		owned_after,
	])
	if owned_before or record.is_empty() or not owned_after:
		push_error("the production fusion commit should acquire Spectral Twin Throw from an unowned state")
		_failed = true

	var controller := ActiveItemThrowController.new()
	var owner := FakeOwner.new()
	var registry := FakeRegistry.new()
	registry.perk_state = perk_state
	var counts: Dictionary = {}
	for item_name: String in DRIVEN_ITEMS:
		controller._release_pending_throw(
			owner,
			{
				"item_name": item_name,
				"start_position": Vector2(377.5, 705.0),
				"target_position": Vector2(380.0, 150.0),
				PerkFusionSpectralTwinThrowState.FORCED_ROLL_KEY: 0.0,
			},
			registry
		)
		counts[item_name] = _projectile_count(controller, item_name)

	# 스폰 프레임에는 실체와 허상이 같은 손끝에 겹쳐 있다. 프로덕션 update 를 몇
	# 프레임 돌려 실제로 두 발이 갈라진 뒤의 화면을 캡처한다.
	for _frame in range(26):
		controller.throw_grenade_flare.update_grenades(controller, owner, registry, 1.0 / 60.0)
		controller.throw_grenade_flare.update_flares(controller, owner, registry, 1.0 / 60.0)
		controller.throw_molotov.update_molotovs(controller, owner, registry, 1.0 / 60.0)
		controller.throw_banana.update_bananas(controller, owner, registry, 1.0 / 60.0)

	var icon_renderer := RuntimePerkIconRenderer.new()
	icon_renderer.prewarm_assets()
	var throw_probe := ThrowProbe.new()
	throw_probe.controller = controller
	throw_probe.throw_renderer = ActiveItemThrowRenderer.new()
	throw_probe.icon_renderer = icon_renderer
	throw_probe.projectile_counts = counts
	var throw_viewport := SubViewport.new()
	throw_viewport.size = VIEW_SIZE
	throw_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	throw_viewport.transparent_bg = false
	get_root().add_child(throw_viewport)
	throw_viewport.add_child(throw_probe)

	var cutin_probe := CutinProbe.new()
	cutin_probe.sheet = load(SkillCutinOverlayHost.GHOST_SMASHING_CUTIN_SHEET_PATH) as Texture2D
	var cutin_viewport := SubViewport.new()
	cutin_viewport.size = CUTIN_VIEW_SIZE
	cutin_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	cutin_viewport.transparent_bg = false
	get_root().add_child(cutin_viewport)
	cutin_viewport.add_child(cutin_probe)

	throw_probe.queue_redraw()
	cutin_probe.queue_redraw()
	for _frame_index in range(6):
		await process_frame
	await RenderingServer.frame_post_draw

	for item_name: String in DRIVEN_ITEMS:
		var count: int = int(counts.get(item_name, 0))
		print("spectral_twin_throw live: %s projectiles=%d" % [item_name, count])
		if count != 2:
			push_error("%s should spawn the real projectile plus one spectral clone" % item_name)
			_failed = true
	if not throw_probe.icon_drawn:
		push_error("the spectral twin throw icon should draw through the runtime icon renderer")
		_failed = true
	if not cutin_probe.sheet_drawn:
		push_error("the production ghost-smashing cutin sheet should resolve and draw")
		_failed = true

	var throw_image := throw_viewport.get_texture().get_image()
	if throw_image == null or throw_image.is_empty() or throw_image.save_png(CAPTURE_PATH) != OK:
		push_error("failed to save the spectral twin throw live capture")
		_failed = true
	var cutin_image := cutin_viewport.get_texture().get_image()
	if cutin_image == null or cutin_image.is_empty() or cutin_image.save_png(CUTIN_CAPTURE_PATH) != OK:
		push_error("failed to save the cutin capture")
		_failed = true

	throw_probe.queue_free()
	throw_viewport.queue_free()
	cutin_probe.queue_free()
	cutin_viewport.queue_free()
	await process_frame

	if _failed:
		quit(1)
		return
	print(ProjectSettings.globalize_path(CAPTURE_PATH))
	print(ProjectSettings.globalize_path(CUTIN_CAPTURE_PATH))
	print("spectral_twin_throw_live_visual_qa: ok")
	quit(0)


func _projectile_count(controller: Object, item_name: String) -> int:
	match item_name:
		"grenade":
			return controller.grenades.size()
		"flare":
			return controller.flares.size()
		"molotov":
			return controller.molotovs.size()
		"banana":
			return controller.banana_projectiles.size()
	return 0
