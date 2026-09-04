extends SceneTree

# 상승무공 「잔향」 FX 프레임 비용 프로브(헤드리스 CPU 제출 비용).
#
# 같은 장면(잔상 6장 + 상시 층 + 발동 순간)을 즉시모드 경로와 분리형 호스트
# 경로에서 ITERATIONS 회 그려 프레임당 마이크로초를 찍는다. 호스트 API 가 없는
# 커밋(재구축 이전)에서는 즉시모드 선 경로만 재므로 before/after 를 같은
# 스크립트로 비교할 수 있다.
#
# 실행: godot --headless --path godot -s res://tools/perk_fusion_reverb_fx_frame_cost_probe.gd

const PerkFusionByproductRuntime := preload("res://scripts/characters/perk_fusion_byproduct_runtime.gd")
const REVERB_HOST_PATH := "res://scripts/characters/perk_fusion_reverb_fx_host.gd"
const ITERATIONS := 2000
const ROUNDS := 5


class OwnerFixture:
	extends RefCounted
	var player_pos := Vector2(120.0, 676.0)
	var player_paddle_width := 155.0
	var player_paddle_height := 50.0


class Probe:
	extends Node2D
	var runtime: Object = null
	var host: Node = null
	var screen_state: Dictionary = {}
	var iterations := 0
	var result_usec := -1

	func _draw() -> void:
		var start := Time.get_ticks_usec()
		for _index in range(iterations):
			runtime.draw(self, Vector2.ZERO)
			if host != null:
				host.sync_state(screen_state, true)
				host.draw_echo_layer(self)
		result_usec = Time.get_ticks_usec() - start


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var runtime: Object = PerkFusionByproductRuntime.new()
	var owner := OwnerFixture.new()
	var owned := [PerkFusionByproductRuntime.REVERB_ID]
	runtime.on_skill_used(owned)
	runtime.update(1.0 / 60.0, owned, owner)
	for _step in range(8):
		owner.player_pos.x += 26.0
		runtime.update(0.08, owned, owner)
	runtime.on_skill_used(owned)
	runtime.update(0.02, owned, owner)
	var snapshot: Dictionary = runtime.get_snapshot()
	var mode := "immediate_lines"
	var host: Node = null
	if runtime.has_method("get_reverb_fx_snapshot") and ResourceLoader.exists(REVERB_HOST_PATH):
		mode = "modular_host"
		var host_script: Script = load(REVERB_HOST_PATH)
		host_script.call("prewarm_assets")
		host = host_script.new()
		get_root().add_child(host)
		host.prewarm_node_pipeline()
		runtime.bind_reverb_fx_host(host)
	var probe := Probe.new()
	probe.runtime = runtime
	probe.host = host
	probe.iterations = ITERATIONS
	if host != null:
		var fx_snapshot: Dictionary = runtime.get_reverb_fx_snapshot()
		probe.screen_state = {
			"active": true,
			"clip_position": Vector2.ZERO,
			"clip_size": Vector2(760.0, 750.0),
			"render_scale": 1.0,
			"shake_offset": Vector2.ZERO,
			"screen_pos": fx_snapshot.get("player_center", Vector2.ZERO),
			"player_center": fx_snapshot.get("player_center", Vector2.ZERO),
			"player_size": fx_snapshot.get("player_size", Vector2(155.0, 50.0)),
			"move_direction": fx_snapshot.get("move_direction", Vector2.RIGHT),
			"move_ratio": fx_snapshot.get("move_ratio", 0.0),
			"phase_sec": fx_snapshot.get("phase_sec", 0.0),
			"flash_ratio": fx_snapshot.get("flash_ratio", 0.0),
			"remaining_sec": fx_snapshot.get("remaining_sec", -1.0),
			"intensity": 1.0,
			"trigger_serial": fx_snapshot.get("trigger_serial", 0),
			"echoes": fx_snapshot.get("echoes", []),
			"echo_lifetime_sec": fx_snapshot.get("echo_lifetime_sec", 0.44),
			"static_lod": false,
		}
	get_root().add_child(probe)
	var samples: Array[float] = []
	for _round in range(ROUNDS):
		probe.result_usec = -1
		probe.queue_redraw()
		await process_frame
		await process_frame
		if probe.result_usec >= 0:
			samples.append(float(probe.result_usec) / float(ITERATIONS))
	samples.sort()
	var median := samples[samples.size() / 2] if not samples.is_empty() else -1.0
	print("perk_fusion_reverb_fx_frame_cost_probe: mode=%s echoes=%d flash=%.2f rounds=%d median_us_per_frame=%.2f min=%.2f max=%.2f" % [
		mode,
		int(snapshot.get("reverb_vfx_echo_count", -1)),
		float(snapshot.get("reverb_vfx_activation_flash_remaining_sec", 0.0)),
		samples.size(),
		median,
		samples[0] if not samples.is_empty() else -1.0,
		samples[samples.size() - 1] if not samples.is_empty() else -1.0,
	])
	if host != null:
		host.queue_free()
	probe.queue_free()
	await process_frame
	quit(0)
