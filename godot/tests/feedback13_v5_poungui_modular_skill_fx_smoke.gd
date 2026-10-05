extends SceneTree

# 포웅귀 4종 스킬 모듈러 FX 씰 — 2026-09-02 절차 조각 재구축(procedural_baked_v2).
# imagegen 아틀라스/매니페스트 폐기. 절차 텍스처 캐시 + MIX 플러시/ADD 정령광 셰이더 +
# GPUParticles2D + Tween 호스트를 프로덕션 드로우 경로(BattleSceneDrawer → 플레이필드
# 드로어 → 스테이지 라우터)로 관통해 봉인한다. 판정·타이밍 불변, LOD 축소 변형,
# 플레이필드 클립(GRT-045/046), 물리 보간 OFF(GRT-039), 프리웜 조회 전용(GRT-003),
# 이벤트 섬광 에지, 부착/해제 수명주기까지 한 파일에서 잠근다.

const BattleViewLayout := preload("res://scripts/core/battle_view_layout.gd")
const BattleDetachedFxHostRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const PounguiTextureCache := preload(
	"res://scripts/stages/stage3/stage3_poungui_fx_texture_cache.gd"
)
const TeddySkillFxHost := preload(
	"res://scripts/stages/stage3/stage3_teddy_skill_fx_host.gd"
)
const PounguiFixture := preload(
	"res://tests/support/feedback13_poungui_fx_production_fixture.gd"
)

const VIEW_SIZE := Vector2i(1400, 1050)
const HOST_NAME := "Stage3TeddySkillFxHost"
const RETIRED_ATLAS_PATH := (
	"res://assets/sprites/stage3/effects/"
	+ "stage3_poungui_skill_fx_4cell_runtime_imagegen_v1.png"
)
const RETIRED_MANIFEST_PATH := (
	"res://assets/sprites/stage3/effects/"
	+ "stage3_poungui_skill_fx_4cell_runtime_imagegen_v1_manifest.json"
)
const SKILL_IDS: Array[String] = ["cotton_throw", "cotton_bomb", "deadly_hug", "heart_beam"]
const MAX_BAKED_PIXELS := 100000
# fps_cap LOD는 max_fps <= 72, high_refresh LOD는 >= 120. 96은 두 게이트 사이의 "normal".
const LOD_FPS_LEGS := [48, 144, 96]

var _failures: Array[String] = []


class DrawHarness:
	extends Node2D

	var fixture: Object = null
	var context: Dictionary = {}
	var surface: Dictionary = {}
	var ball_active := true

	func _draw() -> void:
		fixture.draw_production(self, context)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var old_max_fps := int(Engine.max_fps)
	_verify_prewarm_peek_contract()
	var layout: Dictionary = BattleViewLayout.new().build_game_layout(
		Vector2(VIEW_SIZE),
		760.0,
		750.0
	)
	var fixture := PounguiFixture.new()
	fixture.build()
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	get_root().add_child(viewport)
	var canvas := DrawHarness.new()
	canvas.fixture = fixture
	canvas.surface = layout.duplicate(true)
	viewport.add_child(canvas)
	var reverse := OS.get_environment("FEEDBACK13_V5_REVERSE") == "1"
	for fps_value: Variant in LOD_FPS_LEGS:
		var fps := int(fps_value)
		Engine.max_fps = fps
		var expected_lod := "normal"
		if fps == 48:
			expected_lod = "fps_cap"
		elif fps == 144:
			expected_lod = "high_refresh"
		for skill_id in SKILL_IDS:
			var context: Dictionary = fixture.build_skill_context(skill_id, layout)
			_expect(
				not context.is_empty(),
				"public boss-hit trigger must activate %s" % skill_id
			)
			if reverse:
				context["stage_boss_variant"] = "alice"
			var judgment_before: Dictionary = fixture.get_judgment_snapshot()
			canvas.context = context
			canvas.queue_redraw()
			await process_frame
			await process_frame
			var status: Dictionary = fixture.get_fx_status()
			_expect(
				str(status.get("render_route", "")) == "approved_modular_host"
				and int(status.get("legacy_skill_layer_invocation_total", -1)) == 0,
				"healthy production draw must invoke zero legacy Poungui skill layers"
			)
			_expect(
				bool(status.get("assets_prewarmed", false))
				and bool(status.get("shader_ready", false))
				and bool(status.get("children_built", false)),
				"production Stage 3 prewarm must build the procedural texture/shader channels"
			)
			_expect(
				str(status.get("texture_piece_source", "")) == "procedural_baked_v2"
				and int(status.get("texture_piece_count", 0)) == PounguiTextureCache.PIECE_ROLES.size() + 1
				and (status.get("texture_piece_roles", []) as Array) == Array(PounguiTextureCache.PIECE_ROLES)
				and int(status.get("texture_baked_pixels", 0)) == PounguiTextureCache.total_baked_pixels()
				and int(status.get("texture_baked_pixels", 0)) <= MAX_BAKED_PIXELS
				and not status.has("identity_atlas_path")
				and not status.has("identity_manifest_path")
				and not status.has("approved_identity_textures_promoted"),
				"Poungui host must own procedural baked pieces and no imagegen identity keys"
			)
			_expect(
				(status.get("active_skills", []) as Array) == [skill_id],
				"public %s trigger must project only its production visual channel" % skill_id
			)
			var piece_counts: Dictionary = status.get("visible_piece_counts", {})
			_expect(
				int(piece_counts.get(skill_id, 0)) > 0,
				"%s must retain at least one placed texture piece" % skill_id
			)
			_expect(
				bool(status.get("visible", false))
				and bool(status.get("inside_tree", false))
				and str(status.get("parent_name", "")) == str(canvas.name),
				"BattleSceneDrawer route must attach a visible host to its production canvas"
			)
			var expected_effective := (
				TeddySkillFxHost.REDUCED_PARTICLE_BUDGET
				if expected_lod != "normal"
				else TeddySkillFxHost.FULL_PARTICLE_BUDGET
			)
			_expect(
				str(status.get("lod_reason", "")) == expected_lod
				and bool(status.get("lod_reduced", false)) == (expected_lod != "normal")
				and int(status.get("particle_amount_total", 0)) == TeddySkillFxHost.FULL_PARTICLE_BUDGET
				and int(status.get("particle_amount_effective", 0)) == expected_effective
				and int(status.get("full_particle_budget", 0)) == TeddySkillFxHost.FULL_PARTICLE_BUDGET
				and int(status.get("reduced_particle_budget", 0)) == TeddySkillFxHost.REDUCED_PARTICLE_BUDGET,
				"%d FPS production LOD must retain the declared particle budget (%s)" % [fps, expected_lod]
			)
			_expect(
				status.get("screen_origin", Vector2.ZERO) == layout.get("game_offset", Vector2.ZERO)
				and is_equal_approx(
					float(status.get("render_scale", 0.0)),
					float(layout.get("render_scale", 0.0))
				),
				"screen-space host must consume the production game offset and render scale"
			)
			_expect(
				fixture.get_judgment_snapshot() == judgment_before,
				"renderer synchronization must not mutate production judgments, cooldowns, or timers"
			)
	_verify_clip_and_node_contract(fixture, canvas, layout)
	await _verify_event_edges(fixture, canvas, layout)
	_verify_retired_bitmap_route(fixture)
	var route_status: Dictionary = fixture.get_production_route_status()
	_expect(
		int(route_status.get("battle_scene_draw_count", 0)) >= 12
		and int(route_status.get("scene_context_build_count", 0)) >= 12
		and int(route_status.get("actor_context_build_count", 0)) >= 12
		and int(route_status.get("stage_router_actor_lookup_count", 0)) >= 12,
		"UI-004 must traverse BattleSceneDrawer -> playfield drawer -> stage router"
	)
	canvas.context = fixture.build_inactive_context(layout)
	canvas.queue_redraw()
	await process_frame
	var status: Dictionary = fixture.get_fx_status()
	_expect(
		not bool(status.get("active", true))
		and not bool(status.get("visible", true)),
		"inactive production snapshot must tear down every modular channel"
	)
	await _verify_registry_tear_down(fixture, canvas, layout)
	fixture.reset_renderer()
	status = fixture.get_fx_status()
	_expect(
		not bool(status.get("active", true)),
		"Stage 3 actor reset must preserve detached-host cleanup"
	)
	viewport.queue_free()
	Engine.max_fps = old_max_fps
	await process_frame
	if _failures.is_empty():
		print("feedback13_v5_poungui_procedural_seal: pieces=%d source=procedural_baked_v2 budget=%d/%d" % [
			PounguiTextureCache.PIECE_ROLES.size(),
			TeddySkillFxHost.FULL_PARTICLE_BUDGET,
			TeddySkillFxHost.REDUCED_PARTICLE_BUDGET,
		])
		print("feedback13_v5_poungui_modular_skill_fx_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


# GRT-003: get_texture()는 조회 전용이며 프리웜 사다리는 한 스텝에 조각을 많아야 하나 끝낸다.
# ghost_flame·plush_paw 는 층 전환 로딩 프레임마다 줄 단위로 나눠 구워 여러 스텝을 쓴다
# (stage3_poungui_prewarm_slicing_smoke 가 분할·바이트 동일을 봉인한다).
func _verify_prewarm_peek_contract() -> void:
	TeddySkillFxHost.reset_static_for_test()
	_expect(
		PounguiTextureCache.get_piece_count() == 0
		and PounguiTextureCache.get_texture("cotton_puff") == null
		and PounguiTextureCache.get_texture("plush_paw") == null
		and not PounguiTextureCache.is_prewarmed(),
		"texture cache peek must never bake on miss before prewarm"
	)
	var ladder_steps := 0
	var max_new_pieces := 0
	var previous_pieces := PounguiTextureCache.get_piece_count()
	while not PounguiTextureCache.prewarm_step():
		ladder_steps += 1
		var pieces := PounguiTextureCache.get_piece_count()
		max_new_pieces = maxi(max_new_pieces, pieces - previous_pieces)
		previous_pieces = pieces
		if ladder_steps > 4096:
			break
	_expect(
		ladder_steps >= PounguiTextureCache.PIECE_ROLES.size()
		and max_new_pieces <= 1
		and PounguiTextureCache.get_piece_count() == PounguiTextureCache.PIECE_ROLES.size()
		and PounguiTextureCache.is_prewarmed(),
		"prewarm ladder must bake at most one piece per step"
	)
	for role in PounguiTextureCache.PIECE_ROLES:
		var texture: Texture2D = PounguiTextureCache.get_texture(role)
		_expect(texture != null, "baked piece must be cached: %s" % role)
		if texture == null:
			continue
		var image: Image = texture.get_image()
		_expect(
			image != null and image.has_mipmaps(),
			"baked piece must carry mipmaps for small on-screen sizes: %s" % role
		)
		if image != null:
			_expect(
				_edge_alpha_pixels(image) == 0,
				"baked piece must keep a transparent cell edge: %s" % role
			)


func _verify_clip_and_node_contract(fixture: Object, canvas: DrawHarness, layout: Dictionary) -> void:
	var host_node: Node = canvas.get_node_or_null(HOST_NAME)
	_expect(host_node is Node2D, "modular host must be attached under the production canvas by name")
	if not (host_node is Node2D):
		return
	var host := host_node as Node2D
	_expect(
		host.z_index == 14 and not host.z_as_relative,
		"host must sit in the boss-FX z band with absolute z ordering"
	)
	_expect(
		host.physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"GRT-039: discrete-reposition host must disable physics interpolation"
	)
	_expect(
		host.texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS,
		"host must sample baked pieces with mipmaps"
	)
	var clip: Node = host.get_node_or_null("PounguiPlayfieldClip")
	_expect(clip is Control, "GRT-045: host must own a PlayfieldClip control")
	if clip is Control:
		var clip_control := clip as Control
		_expect(
			clip_control.clip_contents
			and clip_control.size == Vector2(760.0, 750.0)
			and clip_control.position == Vector2.ZERO,
			"PlayfieldClip must cover exactly the 760x750 playfield at host origin"
		)
		var render_scale := float(layout.get("render_scale", 1.0))
		var game_offset: Vector2 = layout.get("game_offset", Vector2.ZERO)
		var world_rect := clip_control.get_global_rect()
		_expect(
			world_rect.position.is_equal_approx(game_offset)
			and world_rect.size.is_equal_approx(Vector2(760.0, 750.0) * render_scale),
			"PlayfieldClip world rect must equal game_offset .. game_offset + 760x750 * render_scale"
		)
		var stray := 0
		for descendant in _collect_descendants(host):
			if (descendant is Sprite2D or descendant is GPUParticles2D) and not clip_control.is_ancestor_of(descendant):
				stray += 1
		_expect(stray == 0, "every piece and particle node must live under the PlayfieldClip")
	var status: Dictionary = fixture.get_fx_status()
	var xform: Transform2D = host.get_viewport().get_final_transform() * host.get_canvas_transform()
	var expected_min: Vector2 = xform * (layout.get("game_offset", Vector2.ZERO) as Vector2)
	var expected_max: Vector2 = xform * (
		(layout.get("game_offset", Vector2.ZERO) as Vector2)
		+ Vector2(760.0, 750.0) * float(layout.get("render_scale", 1.0))
	)
	_expect(
		bool(status.get("playfield_clip_enabled", false))
		and bool(status.get("screen_clip_enabled", false))
		and (status.get("screen_clip_min_px", Vector2.ZERO) as Vector2).is_equal_approx(expected_min)
		and (status.get("screen_clip_max_px", Vector2.ZERO) as Vector2).is_equal_approx(expected_max)
		and int(status.get("screen_clip_material_count", 0)) >= 12,
		"GRT-046: every host material must carry the framebuffer-pixel playfield clip rect"
	)


func _counter(fixture: Object, key: String) -> int:
	var counters: Dictionary = (fixture.get_fx_status() as Dictionary).get("event_counters", {})
	return int(counters.get(key, 0))


# 이벤트 에지: 발사/배치/폭발/소실/착지/충격 섬광이 각 에지에서 정확히 한 번씩 더해진다.
# LOD 루프가 이미 채널을 여러 번 열고 닫았으므로 절대값이 아니라 증분으로 본다.
func _verify_event_edges(fixture: Object, canvas: DrawHarness, layout: Dictionary) -> void:
	Engine.max_fps = 96
	# 사혼포옹: 돌진 3스텝 → 영역 40스텝. rush→zone 전환에서 착지 섬광 + 영역 진입.
	var landing_before := _counter(fixture, "hug_landing")
	var zone_before := _counter(fixture, "hug_zone_enter")
	canvas.context = fixture.build_skill_context("deadly_hug", layout)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var rush_status: Dictionary = fixture.get_fx_status()
	_expect(str(rush_status.get("hug_phase", "")) == "rush", "deadly_hug three-step snapshot must be the rush phase")
	canvas.context = fixture.build_skill_context("deadly_hug", layout, 40)
	canvas.queue_redraw()
	await process_frame
	canvas.queue_redraw()
	await process_frame
	var zone_status: Dictionary = fixture.get_fx_status()
	_expect(
		str(zone_status.get("hug_phase", "")) == "zone"
		and _counter(fixture, "hug_landing") == landing_before + 1
		and _counter(fixture, "hug_zone_enter") == zone_before + 1
		and int((zone_status.get("visible_piece_counts", {}) as Dictionary).get("deadly_hug", 0)) >= 6,
		"deadly_hug landing must fire exactly one landing flash and zone entry"
	)
	# 심광충파: 발사 에지(뮤즐) → 충격 에지(모트 등장, 두 프레임 연속이어도 한 번).
	var launch_before := _counter(fixture, "heart_launch")
	var impact_before := _counter(fixture, "heart_impact")
	var heart_context: Dictionary = fixture.build_skill_context("heart_beam", layout)
	canvas.context = heart_context
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var impact_context: Dictionary = heart_context.duplicate(true)
	impact_context["stage3_teddy_heart_projectile"] = {}
	impact_context["stage3_teddy_heart_trail"] = []
	impact_context["stage3_teddy_heart_particles"] = [
		{"pos": Vector2(360.0, 690.0), "vel": Vector2(2.0, -1.0), "life": 1.0, "size": 4.0},
		{"pos": Vector2(400.0, 700.0), "vel": Vector2(-2.0, -1.0), "life": 0.9, "size": 5.0},
	]
	canvas.context = impact_context
	canvas.queue_redraw()
	await process_frame
	canvas.queue_redraw()
	await process_frame
	var heart_status: Dictionary = fixture.get_fx_status()
	_expect(
		_counter(fixture, "heart_launch") == launch_before + 1
		and _counter(fixture, "heart_impact") == impact_before + 1
		and int((heart_status.get("visible_piece_counts", {}) as Dictionary).get("heart_beam", 0)) == 2,
		"heart_beam must fire one muzzle flash and one impact flash across repeated mote frames"
	)
	# 면화폭뢰: 상태가 내보내는 이벤트 serial(배치/폭발/소실)만으로 섬광이 정확히 한 번씩 난다.
	var deploy_before := _counter(fixture, "bomb_deploy")
	var burst_before := _counter(fixture, "bomb_burst")
	var vanish_before := _counter(fixture, "bomb_vanish")
	var bomb_context: Dictionary = fixture.build_skill_context("cotton_bomb", layout)
	canvas.context = bomb_context
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var bombs: Array = bomb_context.get("stage3_teddy_cotton_bombs", [])
	var base_serial := int(bomb_context.get("stage3_teddy_cotton_bomb_event_serial", 0))
	var base_events: Array = bomb_context.get("stage3_teddy_cotton_bomb_events", [])
	_expect(
		bombs.size() >= 3
		and base_serial >= 1
		and not base_events.is_empty()
		and str((base_events.back() as Dictionary).get("kind", "")) == "deploy",
		"cotton_bomb twelve-step snapshot must deploy mines and publish a deploy event"
	)
	_expect(
		_counter(fixture, "bomb_deploy") == deploy_before + 1,
		"cotton_bomb deploy event must fire exactly one deploy flash"
	)
	# 폭발 1: 지뢰 하나가 파편 4개로 터진다. 파편 배열은 렌더 풀(20)을 꽉 채우도록 늘린다.
	var anchor: Vector2 = (
		(bomb_context.get("boss_pos", Vector2(330.0, 25.0)) as Vector2)
		+ Vector2(50.0, 40.0)
	)
	var explode_pos_a: Vector2 = (bombs[0] as Dictionary).get("pos", Vector2.ZERO)
	var explode_pos_b: Vector2 = (bombs[1] as Dictionary).get("pos", Vector2.ZERO)
	var padded_fragments: Array = []
	for fragment_index in range(16):
		padded_fragments.append({
			"pos": Vector2(60.0 + 40.0 * float(fragment_index), 300.0),
			"vel": Vector2.ZERO,
			"remaining": 1.2,
			"size": 10.0,
			"wobble": 0.0,
		})
	for fragment_index in range(4):
		padded_fragments.append({
			"pos": explode_pos_a,
			"vel": Vector2.from_angle(float(fragment_index) * PI * 0.5) * 3.0,
			"remaining": 1.5,
			"size": 11.0,
			"wobble": 0.0,
		})
	var explode_context: Dictionary = bomb_context.duplicate(true)
	(explode_context["stage3_teddy_cotton_bombs"] as Array).remove_at(0)
	explode_context["stage3_teddy_cotton_fragments"] = padded_fragments
	var events_a: Array = base_events.duplicate(true)
	events_a.append({"serial": base_serial + 1, "kind": "explode", "pos": explode_pos_a})
	explode_context["stage3_teddy_cotton_bomb_events"] = events_a
	explode_context["stage3_teddy_cotton_bomb_event_serial"] = base_serial + 1
	canvas.context = explode_context
	canvas.queue_redraw()
	await process_frame
	canvas.queue_redraw()
	await process_frame
	var host_node: Node = canvas.get_node_or_null(HOST_NAME)
	var burst_channel: Node = host_node.find_child("CottonBombModularChannel", true, false) if host_node != null else null
	_expect(
		_counter(fixture, "bomb_burst") == burst_before + 1
		and burst_channel is Node2D
		and _visible_burst_flash_count(host_node, burst_channel, explode_pos_a) == 1,
		"explode event beyond the fragment render window must burst once at the event position"
	)
	_expect(
		(burst_channel as Node2D).position.is_equal_approx(anchor) if burst_channel is Node2D else false,
		"cotton_bomb channel must stay anchored at the boss bottom center"
	)
	# 폭발 2: 파편 총수는 그대로(오래된 4개 제거 + 새 4개)인데 새 serial이 온다 → 그래도 터져야 한다.
	var swapped_fragments: Array = padded_fragments.duplicate(true)
	for fragment_index in range(4):
		swapped_fragments.remove_at(0)
	for fragment_index in range(4):
		swapped_fragments.append({
			"pos": explode_pos_b,
			"vel": Vector2.from_angle(float(fragment_index) * PI * 0.5) * 3.0,
			"remaining": 1.5,
			"size": 9.0,
			"wobble": 0.0,
		})
	var explode_context_b: Dictionary = explode_context.duplicate(true)
	(explode_context_b["stage3_teddy_cotton_bombs"] as Array).remove_at(0)
	explode_context_b["stage3_teddy_cotton_fragments"] = swapped_fragments
	var events_b: Array = events_a.duplicate(true)
	events_b.append({"serial": base_serial + 2, "kind": "explode", "pos": explode_pos_b})
	explode_context_b["stage3_teddy_cotton_bomb_events"] = events_b
	explode_context_b["stage3_teddy_cotton_bomb_event_serial"] = base_serial + 2
	canvas.context = explode_context_b
	canvas.queue_redraw()
	await process_frame
	canvas.queue_redraw()
	await process_frame
	_expect(
		_counter(fixture, "bomb_burst") == burst_before + 2
		and _visible_burst_flash_count(host_node, burst_channel, explode_pos_b) == 1,
		"explode event with an unchanged fragment count must still burst at the new position"
	)
	# 동시 폭발: 한 컨텍스트에 폭발 이벤트 2개 → 서로 다른 두 좌표의 섬광 노드가 동시에 켜진다.
	var explode_pos_c := Vector2(140.0, 420.0)
	var explode_pos_d := Vector2(620.0, 560.0)
	var simultaneous_context: Dictionary = explode_context_b.duplicate(true)
	var events_cd: Array = events_b.duplicate(true)
	events_cd.append({"serial": base_serial + 3, "kind": "explode", "pos": explode_pos_c})
	events_cd.append({"serial": base_serial + 4, "kind": "explode", "pos": explode_pos_d})
	simultaneous_context["stage3_teddy_cotton_bomb_events"] = events_cd
	simultaneous_context["stage3_teddy_cotton_bomb_event_serial"] = base_serial + 4
	canvas.context = simultaneous_context
	canvas.queue_redraw()
	await process_frame
	canvas.queue_redraw()
	await process_frame
	_expect(
		_counter(fixture, "bomb_burst") == burst_before + 4
		and _visible_burst_flash_count(host_node, burst_channel, explode_pos_c) == 1
		and _visible_burst_flash_count(host_node, burst_channel, explode_pos_d) == 1
		and _visible_burst_flash_count(host_node, burst_channel, explode_pos_b) == 1,
		"two explode events in one tick must light two distinct burst nodes at their own positions"
	)
	# 자연 만료: 남은 지뢰 전부가 같은 틱에 사라지고 파편도 없다 → 소실 팝이 지뢰 수만큼, 채널은 유지.
	var remaining_bombs: Array = simultaneous_context.get("stage3_teddy_cotton_bombs", [])
	var vanish_events: Array = events_cd.duplicate(true)
	var vanish_serial := base_serial + 4
	for bomb_value in remaining_bombs:
		vanish_serial += 1
		vanish_events.append({
			"serial": vanish_serial,
			"kind": "vanish",
			"pos": (bomb_value as Dictionary).get("pos", Vector2.ZERO),
		})
	var expiry_context: Dictionary = simultaneous_context.duplicate(true)
	expiry_context["stage3_teddy_cotton_bombs"] = []
	expiry_context["stage3_teddy_cotton_fragments"] = []
	expiry_context["stage3_teddy_cotton_bomb_events"] = vanish_events
	expiry_context["stage3_teddy_cotton_bomb_event_serial"] = vanish_serial
	canvas.context = expiry_context
	canvas.queue_redraw()
	await process_frame
	var expiry_status: Dictionary = fixture.get_fx_status()
	_expect(
		remaining_bombs.size() >= 1
		and _counter(fixture, "bomb_vanish") == vanish_before + remaining_bombs.size()
		and (expiry_status.get("active_skills", []) as Array).has("cotton_bomb"),
		"natural expiry of the last mines must fire one vanish pop per mine and hold the channel"
	)
	for _hold_frame in range(60):
		canvas.queue_redraw()
		await process_frame
	var released_status: Dictionary = fixture.get_fx_status()
	_expect(
		not (released_status.get("active_skills", []) as Array).has("cotton_bomb")
		and _counter(fixture, "bomb_vanish") == vanish_before + remaining_bombs.size(),
		"cotton_bomb channel must release after the vanish pops finish without re-firing"
	)
	# 상태 교체(serial 되감김): 새 상태의 첫 이벤트는 다시 발화하되 이력 없는 되감김은 아무것도 쏘지 않는다.
	var rewind_context: Dictionary = expiry_context.duplicate(true)
	rewind_context["stage3_teddy_cotton_bomb_events"] = []
	rewind_context["stage3_teddy_cotton_bomb_event_serial"] = 0
	canvas.context = rewind_context
	canvas.queue_redraw()
	await process_frame
	var rewound_status: Dictionary = fixture.get_fx_status()
	_expect(
		not (rewound_status.get("active_skills", []) as Array).has("cotton_bomb")
		and _counter(fixture, "bomb_vanish") == vanish_before + remaining_bombs.size()
		and _counter(fixture, "bomb_burst") == burst_before + 4,
		"serial rewind without events must neither activate the channel nor fire"
	)
	# 면운산화: 준비(5스텝) 뒤 발사(20스텝) 에지에서 발사 섬광 한 번.
	var cotton_before := _counter(fixture, "cotton_launch")
	canvas.context = fixture.build_skill_context("cotton_throw", layout, 5)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var windup_status: Dictionary = fixture.get_fx_status()
	_expect(
		_counter(fixture, "cotton_launch") == cotton_before
		and int((windup_status.get("visible_piece_counts", {}) as Dictionary).get("cotton_throw", 0)) >= 5,
		"cotton_throw windup must show the gathering puffs without a launch flash"
	)
	canvas.context = fixture.build_skill_context("cotton_throw", layout, 20)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var cotton_status: Dictionary = fixture.get_fx_status()
	_expect(
		_counter(fixture, "cotton_launch") == cotton_before + 1
		and int((cotton_status.get("visible_piece_counts", {}) as Dictionary).get("cotton_throw", 0)) >= 2,
		"cotton_throw must fire one launch flash when the windup releases its projectiles"
	)
	_expect(
		_counter(fixture, "hug_landing") == landing_before + 1
		and _counter(fixture, "heart_impact") == impact_before + 1
		and _counter(fixture, "bomb_burst") == burst_before + 4,
		"event counters must persist across channel switches without re-firing"
	)


# 폐기된 비트맵 경로: 파일도, 코드 참조도 남지 않는다.
func _verify_retired_bitmap_route(fixture: Object) -> void:
	_expect(
		not FileAccess.file_exists(RETIRED_ATLAS_PATH)
		and not FileAccess.file_exists(RETIRED_MANIFEST_PATH)
		and not FileAccess.file_exists(RETIRED_ATLAS_PATH + ".import"),
		"retired imagegen atlas, import, and manifest must be gone"
	)
	var host_source := FileAccess.get_file_as_string(
		"res://scripts/stages/stage3/stage3_teddy_skill_fx_host.gd"
	)
	_expect(
		host_source.find("stage3_poungui_skill_fx_4cell") < 0
		and host_source.find("load_imported_texture") < 0
		and host_source.find("AtlasTexture") < 0,
		"host source must not reference imagegen atlas loading"
	)
	for shader_path in ["res://shaders/stage3_teddy_skill_fx.gdshader", "res://shaders/stage3_poungui_spirit_glow.gdshader"]:
		var shader: Resource = ResourceLoader.load(shader_path, "Shader")
		var uniform_names: Array[String] = []
		if shader is Shader:
			for uniform in (shader as Shader).get_shader_uniform_list():
				uniform_names.append(str((uniform as Dictionary).get("name", "")))
		_expect(
			shader is Shader
			and uniform_names.has("screen_clip_enabled")
			and uniform_names.has("screen_clip_min_px")
			and uniform_names.has("envelope"),
			"shader must compile with envelope and screen clip uniforms: %s" % shader_path
		)
	var status: Dictionary = fixture.get_fx_status()
	_expect(
		str(status.get("plush_shader_path", "")) == "res://shaders/stage3_teddy_skill_fx.gdshader"
		and str(status.get("spirit_shader_path", "")) == "res://shaders/stage3_poungui_spirit_glow.gdshader",
		"host status must name both shader families"
	)


# GRT-062: 레지스트리 경계 정리가 호스트를 잠재우고 워밍된 노드는 남긴다.
func _verify_registry_tear_down(fixture: Object, canvas: DrawHarness, layout: Dictionary) -> void:
	canvas.context = fixture.build_skill_context("deadly_hug", layout, 40)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var active_status: Dictionary = fixture.get_fx_status()
	_expect(bool(active_status.get("active", false)), "registry leg needs an active hug zone first")
	var torn := BattleDetachedFxHostRegistry.tear_down_from_canvas(canvas, false)
	var torn_status: Dictionary = fixture.get_fx_status()
	_expect(
		torn >= 1
		and not bool(torn_status.get("active", true))
		and not bool(torn_status.get("visible", true))
		and bool(torn_status.get("children_built", false))
		and str(torn_status.get("hug_phase", "")) == "none",
		"registry tear_down(false) must silence the host while keeping warmed nodes"
	)
	var host_node: Node = canvas.get_node_or_null(HOST_NAME)
	var emitting := 0
	if host_node != null:
		for descendant in _collect_descendants(host_node):
			if descendant is GPUParticles2D and (descendant as GPUParticles2D).emitting:
				emitting += 1
	_expect(emitting == 0, "registry tear_down must stop every particle emitter")


# 지정 좌표(플레이필드)에 켜져 있는 폭발 섬광 노드 수. 풀(CottonBombBurstFlashNN)을 전수 조사한다.
func _visible_burst_flash_count(host_node: Node, burst_channel: Node, playfield_pos: Vector2) -> int:
	if host_node == null or not (burst_channel is Node2D):
		return 0
	var count := 0
	for descendant in _collect_descendants(host_node):
		if not (descendant is Sprite2D) or not str(descendant.name).begins_with("CottonBombBurstFlash"):
			continue
		var flash := descendant as Sprite2D
		if not flash.visible or flash.modulate.a <= 0.01:
			continue
		if (flash.position + (burst_channel as Node2D).position).is_equal_approx(playfield_pos):
			count += 1
	return count


func _collect_descendants(node: Node) -> Array[Node]:
	var result: Array[Node] = []
	for child in node.get_children():
		result.append(child)
		result.append_array(_collect_descendants(child))
	return result


func _edge_alpha_pixels(image: Image) -> int:
	var count := 0
	var width := image.get_width()
	var height := image.get_height()
	for x in range(width):
		if image.get_pixel(x, 0).a > 0.004:
			count += 1
		if image.get_pixel(x, height - 1).a > 0.004:
			count += 1
	for y in range(height):
		if image.get_pixel(0, y).a > 0.004:
			count += 1
		if image.get_pixel(width - 1, y).a > 0.004:
			count += 1
	return count


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
