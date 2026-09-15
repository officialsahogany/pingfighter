extends SceneTree

const Drawer := preload("res://scripts/core/battle_scene_drawer.gd")
const Strip := preload("res://scripts/hud/runtime_perk_hud_strip_renderer.gd")
const Perks := preload("res://scripts/characters/runtime_perk_state.gd")
const Catalog := preload("res://scripts/characters/runtime_perk_catalog.gd")
const Presenter := preload("res://scripts/hud/character_info_overlay_perk_presenter.gd")
const Pso := preload("res://scripts/core/battle_pso_prewarmer.gd")
var _failures: Array[String] = []

class RecordingStrip extends "res://scripts/hud/runtime_perk_hud_strip_renderer.gd":
	var draws := 0
	var tooltips := 0
	func has_visible_entries(_levels: Dictionary, _projection: Dictionary = {}) -> bool:
		return true
	func draw(_canvas: CanvasItem, _levels: Dictionary, _catalog: Object, _icons: Object, _offset: Vector2, _size: Vector2, _projection: Dictionary = {}, _pointer: Vector2 = POINTER_OUTSIDE_VIEW) -> Variant:
		draws += 1
		return {"id": "sensor"}
	func build_hover_tooltip_model(_receipt: Dictionary, _entries: Array) -> Dictionary:
		tooltips += 1
		return {}

class Registry extends RefCounted:
	var modules: Dictionary = {}
	func get_instance(key: String) -> Object:
		return modules.get(key)
	func get_cached_instance(key: String) -> Object:
		return modules.get(key)

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	_expect(not Strip.PERK_HUD_STRIP_ENABLED, "product strip gate must be off")
	var drawer := Drawer.new()
	_expect(drawer.hud_strip_renderer == null, "product boot allocates no strip renderer")
	_expect(drawer.get("_perk_hud_activation_fx_host") == null, "product boot allocates no six-slot FX host")
	var recorder := RecordingStrip.new()
	drawer.hud_strip_renderer = recorder
	var state := Perks.new()
	state.runtime_skill_levels = {"sensor": 1}
	state.notify_runtime_perk_activated("sensor", "auto_dash_started")
	var catalog := Catalog.new()
	var registry := Registry.new()
	registry.modules = {"runtime_perk_state": state, "runtime_perk_catalog": catalog}
	# A real owned perk, a live activation and a forged stale hover receipt must all remain silent.
	for size in [Vector2(760, 750), Vector2(1334, 750)]:
		var hover: Variant = drawer._draw_perk_hud_strip(null, registry, size, {"game_offset": Vector2.ZERO, "game_size": size})
		_expect(hover == null, "product has no hover receipt")
		drawer._draw_perk_hud_strip_tooltip(null, registry, size, {"perk_state": state, "perk_catalog": catalog, "levels": state.runtime_skill_levels})
		drawer._update_perk_hud_activation_fx(null, registry, state, state.runtime_skill_levels, catalog, {}, Vector2.ZERO, size)
		drawer._request_perk_hud_activation_fx_host_rebuild(state.get_runtime_perk_hud_activation_snapshot())
	await process_frame
	_expect(recorder.draws == 0 and recorder.tooltips == 0, "product strip draw=0 tooltip=0")
	_expect(drawer.get("_perk_hud_activation_fx_host") == null, "activation/rebuild cannot enable a disabled host")
	_expect(not Presenter.build_acquired_perks(state.runtime_skill_levels, catalog, state, state.get_snapshot()).is_empty(), "TAB presenter still returns owned perks")
	var pso := Pso.new()
	pso._prepare_runtime_perk_hud_activation_host()
	pso._prewarm_runtime_perk_hud_activation_shader_state()
	_expect(pso.get("_runtime_perk_activation_fx_host") == null, "boot PSO has no retired-strip host or shader submission")
	pso.free()
	# Independent enabled leg prevents the disabled assertion from masking a dead spy.
	var enabled := Drawer.new(true)
	var enabled_recorder := RecordingStrip.new()
	enabled.hud_strip_renderer = enabled_recorder
	var hover: Variant = enabled._draw_perk_hud_strip(null, registry, Vector2(760, 750), {"game_offset": Vector2.ZERO, "game_size": Vector2(760, 750)})
	_expect(hover is Dictionary and enabled_recorder.draws == 1, "enabled fixture exercises the real drawer branch")
	_expect(enabled.get("_perk_hud_activation_fx_host") != null, "enabled fixture prepares the fixed FX pool")
	print("PW6_STRIP product_draws=%d product_tooltips=%d enabled_draws=%d TAB=preserved PSO_hosts=0" % [recorder.draws, recorder.tooltips, enabled_recorder.draws])
	enabled = null
	drawer = null
	if _failures.is_empty():
		print("perk_hud_strip_disabled_smoke: ok")
	else:
		for failure in _failures:
			push_error(failure)
	quit(0 if _failures.is_empty() else 1)

func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
