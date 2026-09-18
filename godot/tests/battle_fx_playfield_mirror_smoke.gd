extends SceneTree

# 경화수월(스테이지3 앨리스) 좌우 반전 × 노드 FX 호스트 — 코덱스 2차 리뷰 P2(67b98d41e) 후속(2026-09-19).
# 즉시 드로우는 draw_set_transform 으로 뒤집히지만 노드 호스트는 그 변환을 물려받지 않는다.
# 계약 1) 레지스트리 스코프 반전: 씬 드로어가 플레이필드 변환을 해석한 직후 BattleFxRegistry.sync_playfield_mirror 로
#         배틀·지도 국면 스코프에 전장 중심축 기준 x 반전을 건다. 스크린 스코프(HUD)는 절대 뒤집지 않는다. 꺼지면 항등.
# 계약 2) 캔버스 직속(스코프 밖) 호스트 4종 — 기력구·월담 폭발·총기·오딘의 눈 — 은 node_fx_layout / 액터 컨텍스트의
#         mirrored + mirror_axis_x 로 자기 반전을 건다(축 = 전장 중심 + 셰이크·rs).
# 계약 3) 드로우 컨텍스트 빌더가 stage3_alice_mirror_active 를 실어 준다(직접 부착 호스트가 읽는 유일한 경로).
const Registry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const OwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")
const SceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const EnergyBallRenderer := preload("res://scripts/ball/energy_ball_renderer.gd")
const WallLeapBlastHost := preload("res://scripts/characters/viper_wall_leap_blast_fx_host.gd")
const FirearmRenderer := preload("res://scripts/stages/stage1/stage1_commando_firearm_renderer.gd")
const FirearmHost := preload("res://scripts/stages/stage1/stage1_commando_firearm_fx_host.gd")
const OdinsHost := preload("res://scripts/items/odins_eye_presentation_fx_host.gd")
const HudDentHost := preload("res://scripts/effects/hud_orb_dent_fx_host.gd")

var _failures: Array[String] = []


class MirrorCanvas extends Node2D:
	var current_stage := 3
	var stage_boss_variant := "alice"
	var stage3_alice_mirror_active := false


class ProbeHost extends "res://scripts/core/battle_field_fx_host.gd":
	func tear_down(free_self: bool = false) -> void:
		super.tear_down(free_self)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _scope_mirror_contract()
	await _direct_host_contract()
	_context_contract()
	for failure in _failures:
		push_error(failure)
	if _failures.is_empty():
		print("battle_fx_playfield_mirror_smoke: ok")
	quit(0 if _failures.is_empty() else 1)


func _scope_mirror_contract() -> void:
	var canvas := MirrorCanvas.new()
	canvas.name = "MirrorScopeCanvas"
	root.add_child(canvas)
	var battle := ProbeHost.new()
	battle.name = "MirrorProbeBattle"
	battle.position = Vector2(100.0, 50.0)
	battle.attach_to_canvas(canvas)
	var map_phase := ProbeHost.new()
	map_phase.name = "MirrorProbeMapPhase"
	map_phase.position = Vector2(100.0, 50.0)
	Registry.attach_map_phase_host(map_phase, canvas)
	var screen := ProbeHost.new()
	screen.name = "MirrorProbeScreen"
	screen.position = Vector2(100.0, 50.0)
	Registry.attach_screen_host(screen, canvas)
	_expect(str(battle.get_parent().name) == Registry.SCOPE_NAME and Registry.is_map_phase_scope(map_phase.get_parent()) and Registry.is_screen_scope(screen.get_parent()), "three scope kinds attach three hosts to three distinct scopes")
	Registry.sync_playfield_mirror(canvas, true, 1000.0)
	_expect(is_equal_approx(battle.global_position.x, 1900.0) and battle.get_global_transform().x.x < 0.0 and is_equal_approx(battle.global_position.y, 50.0), "mirror on: the battle scope flips x about the axis (x' = 2·axis − x), y untouched (%s)" % str(battle.global_position))
	_expect(is_equal_approx(map_phase.global_position.x, 1900.0) and map_phase.get_global_transform().x.x < 0.0, "mirror on: the map-phase scope flips too (ROUTE_AIM hosts in battle)")
	_expect(is_equal_approx(screen.global_position.x, 100.0) and screen.get_global_transform().x.x > 0.0, "negative: the screen scope (HUD) never flips")
	Registry.sync_playfield_mirror(canvas, false, 1000.0)
	_expect(is_equal_approx(battle.global_position.x, 100.0) and battle.get_global_transform().x.x > 0.0 and is_equal_approx(map_phase.global_position.x, 100.0), "mirror off: scopes return to identity")
	# 씬 드로어 축 공식과 실제 플레이필드 변환의 일치: 플레이어 = origin + pos·scale, 호스트 = 축 반전.
	var scene: Object = SceneDrawer.new()
	var surface := {"context_owner": canvas, "width": 1334.0, "game_offset": Vector2(40.0, 20.0), "render_scale": 1.5, "shake_offset": Vector2(6.0, -3.0)}
	canvas.stage3_alice_mirror_active = true
	var transform_state: Dictionary = scene._resolve_playfield_transform(surface)
	var axis: float = float(transform_state.origin.x) - 1334.0 * absf(float(transform_state.scale.x)) * 0.5
	Registry.sync_playfield_mirror(canvas, bool(transform_state.mirrored), axis)
	var field_pos := Vector2(300.0, 650.0)
	battle.position = Vector2(40.0, 20.0) + (field_pos + Vector2(6.0, -3.0)) * 1.5
	var player_screen: Vector2 = transform_state.origin + field_pos * Vector2(transform_state.scale)
	_expect(bool(transform_state.mirrored) and battle.global_position.distance_to(player_screen) < 0.01, "shaken mirror: a host placed at the unmirrored screen point lands on the immediate-draw mirrored player point (%s vs %s)" % [str(battle.global_position), str(player_screen)])
	var scene_source := FileAccess.get_file_as_string("res://scripts/core/battle_scene_drawer.gd")
	var scene_start := scene_source.find("func _draw_transformed_playfield_scene(")
	var resolve_at := scene_source.find("_resolve_playfield_transform(surface)", scene_start)
	var sync_at := scene_source.find("BattleFxRegistry.sync_playfield_mirror(", scene_start)
	_expect(scene_start >= 0 and resolve_at >= 0 and sync_at > resolve_at and sync_at < scene_source.find("canvas.draw_set_transform(", scene_start), "scene drawer syncs the scope mirror right after resolving the playfield transform, before drawing")
	Registry.tear_down_from_canvas(canvas, true)
	canvas.queue_free()
	await process_frame


func _direct_host_contract() -> void:
	var canvas := MirrorCanvas.new()
	canvas.name = "MirrorDirectCanvas"
	root.add_child(canvas)
	var axis_no_shake := 40.0 + 1334.0 * 1.5 * 0.5
	var shake := Vector2(6.0, -3.0)
	# 기력구: 렌더러가 배치를 뒤집어 넘기고 호스트 x 배율을 음수로.
	var ball_renderer: Object = EnergyBallRenderer.new()
	# 제품 부트 프리웜과 같은 순서: 호스트를 먼저 캔버스에 붙인다(드로우 경로는 지연 부착이라 같은 프레임엔 null).
	ball_renderer._ensure_fx_host(canvas)
	var layout := {"screen_pos": Vector2(40.0, 20.0) + (Vector2(300.0, 650.0) + shake) * 1.5, "render_scale": 1.5, "game_offset": Vector2(40.0, 20.0), "shake_offset": shake, "mirrored": true, "mirror_axis_x": axis_no_shake}
	ball_renderer._sync_node_fx(canvas, Vector2(300.0, 650.0), false, Vector2(4.0, -2.0), layout, {"pos": Vector2(300.0, 650.0), "intensity": 0.5, "kind": "hit", "event_id": 1}, "", 1.0, {})
	var ball_host: Node2D = canvas.get_node_or_null("EnergyBallFxHost") as Node2D
	var expected_x: float = 2.0 * (axis_no_shake + shake.x * 1.5) - float(layout.screen_pos.x)
	# Node2D.scale 은 결정식이 음수면 부호를 y 로 보내 읽히므로(Transform2D.get_scale) 변환의 x 기저로 판정한다.
	_expect(ball_host != null and is_equal_approx(ball_host.position.x, expected_x) and ball_host.transform.x.x < 0.0, "energy ball: mirrored screen x about the shaken axis and a flipped x basis (%s scale=%s basis=%s)" % [str(ball_host.position if ball_host != null else Vector2.INF), str(ball_host.scale if ball_host != null else Vector2.INF), str(ball_host.transform.x if ball_host != null else Vector2.INF)])
	# 접촉 찌그러짐(회전+비등방 배율)도 반사 켤레로 뒤집힌다: 회전 −θ, x 배율 음수.
	ball_renderer._sync_node_fx(canvas, Vector2(300.0, 650.0), false, Vector2(4.0, -2.0), layout, {}, "", 1.0, {"active": true, "axis": Vector2(1.0, 1.0), "axis_scale": 1.3, "perpendicular_scale": 0.8})
	_expect(ball_host != null and is_equal_approx(ball_host.rotation, -Vector2(1.0, 1.0).angle()) and ball_host.scale.x < 0.0 and ball_host.scale.y > 0.0, "energy ball: contact deformation under the mirror flips the rotation sign and the x scale (rot=%.3f scale=%s)" % [ball_host.rotation if ball_host != null else 0.0, str(ball_host.scale if ball_host != null else Vector2.INF)])
	layout["mirrored"] = false
	ball_renderer._sync_node_fx(canvas, Vector2(300.0, 650.0), false, Vector2(4.0, -2.0), layout, {}, "", 1.0, {})
	_expect(ball_host != null and ball_host.position == layout.screen_pos and ball_host.transform.x.x > 0.0, "energy ball negative: unmirrored layout keeps the plain placement")
	# 월담 폭발: 호스트 자체를 축 기준으로 뒤집는다(스크린 좌표 입력은 그대로).
	var blast := WallLeapBlastHost.new()
	blast.name = "MirrorProbeBlast"
	canvas.add_child(blast)
	blast.sync_state({"active": true, "phase": "blast", "progress": 0.3, "origin_screen": Vector2(500.0, 900.0), "hit_screen": Vector2(520.0, 880.0), "playfield_origin_screen": Vector2(40.0, 20.0), "playfield_size_screen": Vector2(2001.0, 1125.0), "hit": true, "render_scale": 1.5, "mirrored": true, "mirror_axis_x": axis_no_shake + shake.x * 1.5}, true)
	_expect(is_equal_approx(blast.position.x, 2.0 * (axis_no_shake + shake.x * 1.5)) and blast.transform.x.x < 0.0 and blast.transform.y.y > 0.0, "wall-leap blast: host flips about the shaken axis (%s basis=%s)" % [str(blast.position), str(blast.transform.x)])
	blast.sync_state({"active": true, "phase": "blast", "progress": 0.3, "origin_screen": Vector2(500.0, 900.0), "render_scale": 1.5, "mirrored": false}, true)
	_expect(blast.position == Vector2.ZERO and blast.transform.x.x > 0.0 and blast.transform.x.x == 1.0, "wall-leap blast negative: identity when unmirrored")
	# 총기: 렌더러 레이아웃이 mirrored/axis 를 싣고, 호스트가 자기 반전을 건다(형태 소스 계약).
	var firearm_layout: Dictionary = FirearmRenderer.new()._build_fx_host_layout({"game_offset": Vector2(40.0, 20.0), "render_scale": 1.5, "game_size": Vector2(2001.0, 1125.0), "stage_boss_variant": "alice", "stage3_alice_mirror_active": true})
	_expect(bool(firearm_layout.mirrored) and is_equal_approx(float(firearm_layout.mirror_axis_x), axis_no_shake), "firearm: the fx host layout carries the mirror flag and the unshaken axis (%s)" % str(firearm_layout))
	var firearm_off: Dictionary = FirearmRenderer.new()._build_fx_host_layout({"game_offset": Vector2(40.0, 20.0), "render_scale": 1.5, "stage_boss_variant": "teddy_bear", "stage3_alice_mirror_active": true})
	_expect(not bool(firearm_off.mirrored), "firearm negative: a non-alice variant never mirrors even with a stale flag")
	var firearm_source := FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_commando_firearm_fx_host.gd")
	_expect(firearm_source.contains("position.x = 2.0 * (float(_state.get(\"mirror_axis_x\", 0.0)) + shake_offset.x * render_scale) - position.x") and firearm_source.contains("scale.x = -render_scale"), "firearm host applies the shaken-axis flip and a negative x scale")
	# 오딘의 눈: 전장 좌표 콘텐츠 → 원점 오른쪽 끝(+2·shake), x 배율 음수.
	var odins := OdinsHost.new()
	odins.name = "MirrorProbeOdins"
	canvas.add_child(odins)
	odins.sync_state({}, Vector2(300.0, 700.0), Vector2(80.0, 20.0), shake, {"game_offset": Vector2(40.0, 20.0), "game_size": Vector2(2001.0, 1125.0), "render_scale": 1.5, "mirrored": true, "mirror_axis_x": axis_no_shake})
	_expect(is_equal_approx(odins.position.x, 2.0 * (axis_no_shake + shake.x * 1.5) - 40.0) and is_equal_approx(odins.transform.x.x, -1.5) and is_equal_approx(odins.transform.y.y, 1.5), "odin's eye: origin moves to the mirrored right edge (+2·shake) with a flipped x basis (%s basis=%s)" % [str(odins.position), str(odins.transform.x)])
	odins.sync_state({}, Vector2(300.0, 700.0), Vector2(80.0, 20.0), shake, {"game_offset": Vector2(40.0, 20.0), "game_size": Vector2(2001.0, 1125.0), "render_scale": 1.5})
	_expect(odins.position == Vector2(40.0, 20.0) and is_equal_approx(odins.transform.x.x, 1.5), "odin's eye negative: plain placement without the flag")
	# HUD 구슬 찌그러짐 호스트는 스크린 스코프(반전 제외).
	var dent := HudDentHost.new()
	dent.name = "MirrorProbeDent"
	dent.attach_to_canvas(canvas)
	_expect(dent.get_parent() != null and Registry.is_screen_scope(dent.get_parent()), "HUD orb dent host attaches to the screen scope")
	Registry.sync_playfield_mirror(canvas, true, 1000.0)
	_expect(dent.get_global_transform().x.x > 0.0, "negative: the HUD dent host is not flipped by the playfield mirror")
	Registry.tear_down_from_canvas(canvas, true)
	canvas.queue_free()
	await process_frame


func _context_contract() -> void:
	var scene_context := FileAccess.get_file_as_string("res://scripts/core/battle_draw_playfield_scene_context.gd")
	var actor_context := FileAccess.get_file_as_string("res://scripts/core/battle_draw_actor_context.gd")
	_expect(scene_context.contains("\"stage3_alice_mirror_active\": bool(_get_owner_value(owner, \"stage3_alice_mirror_active\", false))"), "the playfield scene context reads the mirror flag from the owner")
	_expect(actor_context.contains("\"stage3_alice_mirror_active\": bool(context.get(\"stage3_alice_mirror_active\", false))"), "the actor context forwards the mirror flag to actor renderers")
	_expect(OwnerReader.is_alice_mirror_context({"stage_boss_variant": "alice", "stage3_alice_mirror_active": true}) and not OwnerReader.is_alice_mirror_context({"stage_boss_variant": "alice"}) and not OwnerReader.is_alice_mirror_context({"stage_boss_variant": "teddy_bear", "stage3_alice_mirror_active": true}), "the shared context predicate needs the alice variant and the live flag")
	var effects_source := FileAccess.get_file_as_string("res://scripts/core/battle_playfield_effects_drawer.gd")
	var ball_source := FileAccess.get_file_as_string("res://scripts/core/battle_playfield_ball_drawer.gd")
	_expect(effects_source.contains("\"mirror_axis_x\": game_offset.x + float(draw_context.get(\"width\", 760.0)) * render_scale * 0.5") and ball_source.contains("\"mirrored\": BattleSceneOwnerReader.is_alice_mirror_active(canvas)") and ball_source.contains("\"mirror_axis_x\": game_offset.x + width * render_scale * 0.5"), "both node fx layout builders carry mirrored + mirror_axis_x")


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
