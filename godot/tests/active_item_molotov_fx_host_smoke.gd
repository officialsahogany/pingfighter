extends SceneTree

# Verifies the molotov fire-zone modular VFX host pipeline: prewarm is
# idempotent, the WritheEmber presets + fire_zone_flame shader + baked
# scorch/smoke assets the host depends on stay wired, sync_state with a
# non-zero life ratio actually shows the layered sprite/particle nodes, the
# flame column is clamped to the playfield top and clipped through the
# PlayfieldClip control, the life envelope drives the flame uniforms, and
# trigger_explosion_burst kicks off the one-shot burst tween + spark burst
# without leaking past zone end-of-life.
#
# Regression here usually shows up as either invisible fire zones (preset
# rename / missing prewarm) or as a stuck visible burst sprite from a
# torn-down tween (set_active(false) ordering bug).

const ActiveItemMolotovFxHost := preload("res://scripts/items/active_item_molotov_fx_host.gd")
const ActiveItemThrowRenderer := preload("res://scripts/items/active_item_throw_renderer.gd")
const WritheEmber := preload("res://scripts/effects/writhe_ember_material.gd")

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_prewarm_idempotence()
	_verify_pipeline_status_keys()
	_verify_required_writhe_ember_presets()
	await _verify_host_sync_and_burst()
	await _verify_throw_renderer_deactivates_molotov_pool()

	if _failures.is_empty():
		print("active_item_molotov_fx_host_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_prewarm_idempotence() -> void:
	# prewarm must survive being called repeatedly from the throw_renderer's
	# prewarm_assets() at every stage transition without rebuilding the heat
	# texture or re-loading the WritheEmber shader resource.
	ActiveItemMolotovFxHost.prewarm_assets()
	ActiveItemMolotovFxHost.prewarm_assets()
	ActiveItemMolotovFxHost.prewarm_assets()
	var status: Dictionary = ActiveItemMolotovFxHost.build_pipeline_status()
	_expect(
		bool(status.get("molotov_fx_host_shader_floor_ready", false)),
		"ember floor shader (hongryun_inferno_charge preset) must be ready after prewarm"
	)
	_expect(
		bool(status.get("molotov_fx_host_shader_flame_ready", false)),
		"flame body shader (fire_zone_flame.gdshader + default preset) must be ready after prewarm"
	)
	_expect(
		bool(status.get("molotov_fx_host_shader_burst_ready", false)),
		"explosion burst shader (hongryun_inferno_burst preset) must be ready after prewarm"
	)
	_expect(
		bool(status.get("molotov_fx_host_scorch_ready", false)),
		"scorch ground texture must be baked by prewarm"
	)
	_expect(
		bool(status.get("molotov_fx_host_smoke_ready", false)),
		"smoke puff texture + scale curve + color ramp must be baked by prewarm"
	)
	_expect(
		ActiveItemMolotovFxHost.has_flame_preset(ActiveItemMolotovFxHost.FLAME_PRESET_DEFAULT),
		"default flame preset must exist"
	)
	_expect(
		not ActiveItemMolotovFxHost.has_flame_preset("no_such_fire_preset"),
		"unknown flame preset must not be reported as present (negative leg)"
	)


func _verify_pipeline_status_keys() -> void:
	var status: Dictionary = ActiveItemMolotovFxHost.build_pipeline_status()
	for required_key in [
		"molotov_fx_host_shader_floor_ready",
		"molotov_fx_host_shader_flame_ready",
		"molotov_fx_host_shader_burst_ready",
		"molotov_fx_host_scorch_ready",
		"molotov_fx_host_smoke_ready",
		"molotov_fx_host_particle_amount",
		"molotov_fx_host_smoke_particle_amount",
		"molotov_fx_host_burst_spark_amount",
		"molotov_fx_host_layers",
	]:
		_expect(
			status.has(required_key),
			"molotov FX host pipeline status must include %s for prewarm verification" % required_key
		)
	_expect(
		int(status.get("molotov_fx_host_layers", 0)) >= 7,
		"molotov FX host must declare at least 7 visual layers (scorch + ember bed + flame body + smoke + embers + burst flash + burst sparks)"
	)


func _verify_required_writhe_ember_presets() -> void:
	# Each preset is a contract: a rename or accidental removal must trip
	# this assertion BEFORE the host silently renders a blank sprite at
	# runtime.
	for required_preset in [
		"hongryun_inferno_charge",
		"hongryun_inferno_burst",
	]:
		_expect(
			WritheEmber.has_preset(required_preset),
			"WritheEmber must keep preset '%s' for molotov FX host" % required_preset
		)
	_expect(
		ActiveItemMolotovFxHost.get_flame_shader() != null,
		"fire_zone_flame.gdshader must load for the flame body layer"
	)


func _verify_host_sync_and_burst() -> void:
	var host: Node2D = ActiveItemMolotovFxHost.new()
	get_root().add_child(host)
	await process_frame

	# Active sync with non-zero life ratio shows the layered sprites.
	# zone_pos is passed in screen-space (already game_offset + raw*render_scale
	# converted by the renderer) so the host can drop it straight into position.
	# This protects against the "draw_set_transform doesn't propagate to child
	# Node2Ds" trap documented in CLAUDE.md / memory feedback_godot_draw_set_transform_trap:
	# if the host ever reverts to interpreting zone_pos as game-space, a regression
	# here would catch it because position would no longer match the input pos.
	var test_screen_pos := Vector2(820.0, 240.0)
	host.sync_state({
		"zone_pos": test_screen_pos,
		"width": 150.0,
		"height": 60.0,
		"life_ratio": 1.0,
		"age_frames": 0.0,
		"render_scale": 1.7,
		"quality_scale": 1.0,
	}, true)
	_expect(host.visible, "host should be visible when sync_state is active with life_ratio > 0")
	_expect(
		host.position.is_equal_approx(test_screen_pos),
		"host.position must equal sync_state's screen-space zone_pos exactly — game-coord interpretation would break the playfield clip and leak into pillar chrome"
	)
	_expect(
		is_equal_approx(host.scale.x, 1.7) and is_equal_approx(host.scale.y, 1.7),
		"host.scale must equal sync_state's render_scale so sprite sizes match the rest of the playfield letterbox"
	)
	var status_active: Dictionary = host.get_debug_status()
	_expect(
		bool(status_active.get("floor_shader_ready", false))
			and bool(status_active.get("flame_shader_ready", false))
			and bool(status_active.get("burst_shader_ready", false)),
		"active host should report the ember bed / flame body / burst shader layers wired"
	)
	_expect(
		bool(status_active.get("scorch_visible", false)) and bool(status_active.get("flame_visible", false)),
		"active host must show the scorch ground and the flame body"
	)
	_expect(
		bool(status_active.get("smoke_emitting", false)) and bool(status_active.get("ember_emitting", false)),
		"active full-quality host must emit smoke and embers"
	)
	# Without a game position the column rises the full ratio; with the zone in
	# the boss row (y=45) it is clamped to zone y + FLAME_TOP_OVERSHOOT so the
	# tongues stop at the wall face just above the playfield top.
	_expect(
		is_equal_approx(float(status_active.get("flame_rise", 0.0)), 60.0 * ActiveItemMolotovFxHost.FLAME_RISE_RATIO),
		"flame rise without zone_game_pos must be height * FLAME_RISE_RATIO"
	)
	_expect(
		not bool(status_active.get("clip_enabled", true)),
		"host without playfield_clip_rect must leave the PlayfieldClip control disabled (negative leg)"
	)
	var flame_material: ShaderMaterial = host.get_flame_material_for_tests()
	_expect(
		flame_material != null and is_equal_approx(float(flame_material.get_shader_parameter("life")), 1.0),
		"full life_ratio must drive the flame column envelope to 1.0"
	)

	var clip_rect := Rect2(Vector2(100.0, 50.0), Vector2(760.0, 750.0) * 1.7)
	host.sync_state({
		"zone_pos": test_screen_pos,
		"zone_game_pos": Vector2(380.0, 45.0),
		"playfield_clip_rect": clip_rect,
		"width": 150.0,
		"height": 60.0,
		"life_ratio": 0.10,
		"age_frames": 40.0,
		"render_scale": 1.7,
		"quality_scale": 0.3,
	}, true)
	var status_clamped: Dictionary = host.get_debug_status()
	_expect(
		is_equal_approx(float(status_clamped.get("flame_rise", 0.0)), 45.0 + ActiveItemMolotovFxHost.FLAME_TOP_OVERSHOOT),
		"boss-row zone must clamp the flame rise to zone y + FLAME_TOP_OVERSHOOT (73 < 60 * 1.55 = 93)"
	)
	_expect(bool(status_clamped.get("clip_enabled", false)), "playfield_clip_rect must enable the PlayfieldClip control")
	var clip: Control = host.get_node_or_null("PlayfieldClip") as Control
	var layers: Node2D = host.get_node_or_null("PlayfieldClip/Layers") as Node2D
	_expect(clip != null and layers != null, "host must parent its layers under PlayfieldClip/Layers")
	if clip != null and layers != null:
		# The clip is widened upward by the overshoot (in screen px = units * scale)
		# so the wall-face tongues are not scissored at the playfield top.
		var overshoot_px := ActiveItemMolotovFxHost.FLAME_TOP_OVERSHOOT * 1.7
		var expected_rect := Rect2(
			clip_rect.position - Vector2(0.0, overshoot_px),
			clip_rect.size + Vector2(0.0, overshoot_px)
		)
		_expect(
			clip.position.is_equal_approx((expected_rect.position - test_screen_pos) / 1.7)
				and clip.size.is_equal_approx(expected_rect.size / 1.7),
			"PlayfieldClip must map the overshoot-widened screen clip rect into host-local game units"
		)
		_expect(
			layers.position.is_equal_approx(-clip.position),
			"Layers must cancel the clip offset so child coordinates stay host-local"
		)
	_expect(
		not bool(status_clamped.get("smoke_emitting", true)) and not bool(status_clamped.get("ember_emitting", true)),
		"quality_scale below the particle gate must stop smoke and ember emission (LOD negative leg)"
	)
	if flame_material != null:
		var life_uniform: float = float(flame_material.get_shader_parameter("life"))
		_expect(
			life_uniform < 0.75 and life_uniform > 0.55,
			"dying zone (life_ratio 0.10) must sink the flame column below full height but keep it standing, got %.3f" % life_uniform
		)
	host.sync_state({
		"zone_pos": test_screen_pos,
		"width": 150.0,
		"height": 60.0,
		"life_ratio": 1.0,
		"age_frames": 0.0,
		"render_scale": 1.7,
		"quality_scale": 1.0,
	}, true)

	# Burst is one-shot — triggering it should not change visible-state at
	# the sprite level immediately (the burst sprite turns visible inside
	# the trigger), and the host's parent visibility should stay true.
	host.trigger_explosion_burst()
	await process_frame
	_expect(host.visible, "host should stay visible while the explosion burst tween is in flight")
	_expect(
		bool(host.get_debug_status().get("burst_sparks_emitting", false)),
		"explosion burst must restart the one-shot spark emitter"
	)

	# set_active(false) must hide everything and stop emitting particles in
	# a single call so freed fire zones don't leak GPU work.
	host.set_active(false)
	await process_frame
	_expect(not host.visible, "set_active(false) must hide the host")
	var status_idle: Dictionary = host.get_debug_status()
	_expect(
		not bool(status_idle.get("ember_emitting", false)),
		"set_active(false) must stop the ember particle emission"
	)
	_expect(
		not bool(status_idle.get("smoke_emitting", false))
			and not bool(status_idle.get("burst_sparks_emitting", false)),
		"set_active(false) must stop the smoke and burst spark emitters too"
	)
	_expect(
		not bool(status_idle.get("scorch_visible", false)) and not bool(status_idle.get("flame_visible", false)),
		"set_active(false) must hide the scorch and flame body sprites"
	)

	host.queue_free()


func _verify_throw_renderer_deactivates_molotov_pool() -> void:
	var renderer: Object = ActiveItemThrowRenderer.new()
	var canvas := Node2D.new()
	get_root().add_child(canvas)

	renderer.draw(
		canvas,
		[],
		[],
		[],
		[],
		[],
		[],
		[],
		[],
		[_build_fire_zone()],
		[],
		[],
		[],
		[],
		[],
		[],
		[],
		[],
		[],
		[],
		[],
		[],
		[],
		[],
		Vector2.ZERO
	)
	await process_frame

	var host: Node = canvas.get_node_or_null("ActiveItemMolotovFxHost0")
	_expect(host != null, "throw renderer should create a molotov FX host for active fire zones")
	if host != null:
		_expect(host.visible, "throw renderer molotov host should be visible after active fire zone sync")

	renderer.deactivate_all_hosts()
	await process_frame

	if host != null and is_instance_valid(host):
		_expect(not host.visible, "throw renderer deactivate_all_hosts should hide pooled molotov hosts")
		var status: Dictionary = host.get_debug_status()
		_expect(
			not bool(status.get("ember_emitting", false)),
			"throw renderer deactivate_all_hosts should stop pooled molotov ember emission"
		)

	canvas.queue_free()


func _build_fire_zone() -> Dictionary:
	return {
		"zone_id": 991,
		"position": Vector2(230.0, 520.0),
		"width": 150.0,
		"height": 60.0,
		"duration_frames": 120.0,
		"max_duration_frames": 150.0,
		"age_frames": 1.0,
		"flames": [],
	}


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
