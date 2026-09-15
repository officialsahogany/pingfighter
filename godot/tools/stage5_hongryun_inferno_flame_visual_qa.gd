extends SceneTree

# 배치 V5 — stage5 홍련 전용 화염 셰이더 실창(Vulkan) 픽셀 QA.
#
# 어두운 배경 위 발광 예산을 눈과 수치 둘 다로 확인한다. 같은 호스트를 두 번
# 캡처한다.
#   before — 자식 스프라이트의 재료/텍스처만 예전 WritheEmber 조합으로 되돌린
#            상태. 겹 수·크기·알파 봉투는 완전히 같다.
#   after  — 착지 상태 그대로(전용 화염 셰이더 + 화염 연료 굽기).
# 기하가 동일하므로 두 캡처의 차이는 오직 셰이더와 연료 필드의 차이다.
#
# GRT-065 회귀 감지. blend_add 에서 rgb 를 alpha 로 다시 곱하면 발광이 alpha^2
# 로 죽는다. after 의 발광 예산이 before 보다 낮아지면 여기서 RED 가 난다.

const ChargeHost := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_charge_fx_host.gd")
const TrailHost := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_trail_fx_host.gd")
const BurstHost := preload("res://scripts/stages/stage5/stage5_hongryun_inferno_burst_fx_host.gd")
const WritheEmber := preload("res://scripts/effects/writhe_ember_material.gd")

# 플레이필드 = 풀 캔버스 760x750. 레터박스 인셋을 넣지 않는다.
const VIEW_SIZE := Vector2i(760, 750)
const FX_CENTER := Vector2(380.0, 375.0)
# 홍련 스테이지의 어두운 무대 바닥. 발광 예산은 이 위에서 판정한다.
const DARK_STAGE := Color(0.028, 0.012, 0.020)
const FIXED_ELAPSED := 3.25

var _failures: Array[String] = []
var _report: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var root_window: Window = get_root()
	# 프로젝트는 논리 2020x1246 에 stretch mode="canvas_items" 다. 그대로 두면
	# 760x750 창에서 캔버스가 0.376 배로 축소돼 FX 가 좌상단에 조그맣게 찍히고,
	# 배경 ColorRect 도 화면의 일부만 덮어 발광 예산 측정이 기본 회색 배경에
	# 압도된다(공허 GREEN). 캡처 레인에서는 1:1 픽셀로 고정한다.
	root_window.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_IGNORE
	root_window.content_scale_size = VIEW_SIZE
	root_window.size = VIEW_SIZE
	var output_dir: String = _resolve_output_dir()
	if DirAccess.make_dir_recursive_absolute(output_dir) != OK:
		_failures.append("could not create output directory: %s" % output_dir)
		_finish()
		return

	await _capture_phase("charge", output_dir)
	await _capture_phase("trail", output_dir)
	await _capture_phase("burst", output_dir)

	for line in _report:
		print(line)
	_finish()


func _finish() -> void:
	if _failures.is_empty():
		print("stage5_hongryun_inferno_flame_visual_qa: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _capture_phase(phase: String, output_dir: String) -> void:
	var backdrop := _make_backdrop()
	get_root().add_child(backdrop)

	var host: Node2D = null
	match phase:
		"charge":
			host = ChargeHost.new()
		"trail":
			host = TrailHost.new()
		_:
			host = BurstHost.new()
	get_root().add_child(host)
	await process_frame

	match phase:
		"charge":
			host.sync_state({
				"phase_active": true,
				"ball_pos": FX_CENTER,
				"render_scale": 1.0,
				"charge_ratio": 0.88,
				"enraged": false,
				"quality_scale": 1.0,
			}, true)
		"trail":
			host.sync_state({
				"phase_active": true,
				"head_pos": FX_CENTER,
				"render_scale": 1.0,
				"trail_elapsed_sec": 2.4,
				"enraged": false,
				"quality_scale": 1.0,
			}, true)
		_:
			host.trigger_burst(FX_CENTER, false, 1.0, 1.0)
			# tween 이 피크에 닿기 전에 찍으면 알파가 0 이라 비교가 무의미하다.
			# tween 을 끊고 피크 강도를 직접 밀어 넣어 결정론적으로 만든다.
			# _process 도 멈춰야 pin 한 elapsed 가 다음 프레임에 안 덮인다.
			host.call("_kill_active_tween")
			host.call("_apply_intensity", 1.0)
			host.set_process(false)
	await process_frame

	var sprites: Array[Sprite2D] = []
	for child in host.get_node("PlayfieldClip/Layers").get_children():
		if child is Sprite2D:
			sprites.append(child as Sprite2D)
	if sprites.is_empty():
		_failures.append("%s host exposed no shader sprites to capture" % phase)
		host.queue_free()
		backdrop.queue_free()
		await process_frame
		return

	# after — 착지 상태.
	_pin_elapsed(sprites)
	await process_frame
	var after_image: Image = await _grab()
	var after_path: String = output_dir.path_join(
		"stage5_hongryun_%s_after_760x750.png" % phase
	)
	_save(after_image, after_path)
	var after_glow: Dictionary = _measure_glow(after_image)

	# before — 재료/텍스처만 예전 조합으로 되돌린다. 기하는 그대로.
	var restore: Array = []
	for sprite in sprites:
		restore.append({"sprite": sprite, "material": sprite.material, "texture": sprite.texture})
	_apply_legacy_writhe(phase, sprites)
	_pin_elapsed(sprites)
	await process_frame
	var before_image: Image = await _grab()
	var before_path: String = output_dir.path_join(
		"stage5_hongryun_%s_before_760x750.png" % phase
	)
	_save(before_image, before_path)
	var before_glow: Dictionary = _measure_glow(before_image)

	for entry_value in restore:
		var entry: Dictionary = entry_value
		var sprite: Sprite2D = entry.get("sprite") as Sprite2D
		if sprite == null:
			continue
		sprite.material = entry.get("material") as Material
		sprite.texture = entry.get("texture") as Texture2D

	host.queue_free()
	backdrop.queue_free()
	await process_frame

	var after_lit: int = int(after_glow.get("lit", 0))
	var before_lit: int = int(before_glow.get("lit", 0))
	var after_mean: float = float(after_glow.get("mean", 0.0))
	var before_mean: float = float(before_glow.get("mean", 0.0))
	var after_max: float = float(after_glow.get("max", 0.0))

	_report.append(
		"stage5_hongryun_inferno_flame_visual_qa: %s lit before=%d after=%d | mean before=%.4f after=%.4f | after_max=%.3f | %s"
		% [phase, before_lit, after_lit, before_mean, after_mean, after_max, after_path]
	)

	# 배경 위생. 이 두 단언이 없으면 배경이 어둡지 않을 때 lit/mean 이 기본
	# 회색에 압도돼 before/after 가 똑같아지고, 그대로 공허 GREEN 이 된다
	# (1차 실행에서 실제로 그렇게 났다).
	_verify_dark_backdrop(after_image, phase)
	var total_samples: int = int(after_glow.get("samples", 1))
	if after_lit > int(float(total_samples) * 0.60):
		_failures.append(
			"%s: %d/%d sampled pixels read as lit — the backdrop is not dark, so the glow budget numbers are meaningless"
			% [phase, after_lit, total_samples]
		)

	if after_lit <= 0:
		_failures.append("%s: dedicated flame shader produced no lit pixels over the dark stage" % phase)
	if after_mean < before_mean * 0.85:
		_failures.append(
			"%s: glow budget regressed on the dark stage (before mean %.4f -> after %.4f). GRT-065 suspect."
			% [phase, before_mean, after_mean]
		)
	if after_max >= 0.999 and after_mean > 0.55:
		_failures.append(
			"%s: flame is blown out (mean %.4f with saturated peak); additive budget is over the top"
			% [phase, after_mean]
		)


func _apply_legacy_writhe(phase: String, sprites: Array[Sprite2D]) -> void:
	var core_preset := "hongryun_inferno_charge"
	match phase:
		"trail":
			core_preset = "hongryun_inferno_trail"
		"burst":
			core_preset = "hongryun_inferno_burst"
	for sprite in sprites:
		var is_ring: bool = str(sprite.name).findn("ring") >= 0
		if is_ring:
			var ring_preset := (
				"hongryun_inferno_burst" if phase == "burst" else "hongryun_inferno_dragon_ring"
			)
			sprite.material = WritheEmber.build_material(ring_preset)
			sprite.texture = ChargeHost._get_dragon_ring_texture()
		else:
			sprite.material = WritheEmber.build_material(core_preset)
			sprite.texture = ChargeHost._get_heat_texture()


func _pin_elapsed(sprites: Array[Sprite2D]) -> void:
	for sprite in sprites:
		var mat: ShaderMaterial = sprite.material as ShaderMaterial
		if mat != null:
			mat.set_shader_parameter("elapsed", FIXED_ELAPSED)


func _grab() -> Image:
	await process_frame
	await process_frame
	var image: Image = get_root().get_texture().get_image()
	if image == null or image.is_empty():
		_failures.append("Vulkan capture was empty")
		return Image.create(1, 1, false, Image.FORMAT_RGBA8)
	return image


func _save(image: Image, path: String) -> void:
	if image.get_size() != VIEW_SIZE:
		_failures.append("expected %s capture, got %s" % [VIEW_SIZE, image.get_size()])
		return
	if image.save_png(path) != OK:
		_failures.append("capture save failed: %s" % path)


# 어두운 배경 위 발광 예산. 무대 바닥보다 확실히 밝은 픽셀만 센다.
func _measure_glow(image: Image) -> Dictionary:
	if image.get_size() != VIEW_SIZE:
		return {"lit": 0, "mean": 0.0, "max": 0.0}
	var floor_luma: float = _luma(DARK_STAGE) + 0.02
	var lit := 0
	var total := 0.0
	var peak := 0.0
	for y in range(0, VIEW_SIZE.y, 2):
		for x in range(0, VIEW_SIZE.x, 2):
			var luma: float = _luma(image.get_pixel(x, y))
			if luma > peak:
				peak = luma
			if luma > floor_luma:
				lit += 1
				total += luma
	var mean: float = 0.0
	if lit > 0:
		mean = total / float(lit)
	var samples: int = int(ceil(float(VIEW_SIZE.y) / 2.0)) * int(ceil(float(VIEW_SIZE.x) / 2.0))
	return {"lit": lit, "mean": mean, "max": peak, "samples": samples}


# 네 모서리가 무대 바닥이어야 배경이 화면 전체를 덮은 것이다.
func _verify_dark_backdrop(image: Image, phase: String) -> void:
	if image.get_size() != VIEW_SIZE:
		return
	var corners := [
		Vector2i(2, 2),
		Vector2i(VIEW_SIZE.x - 3, 2),
		Vector2i(2, VIEW_SIZE.y - 3),
		Vector2i(VIEW_SIZE.x - 3, VIEW_SIZE.y - 3),
	]
	var floor_luma: float = _luma(DARK_STAGE) + 0.02
	for corner in corners:
		var luma: float = _luma(image.get_pixelv(corner))
		if luma > floor_luma:
			_failures.append(
				"%s: capture corner %s luma %.4f is brighter than the dark stage floor %.4f — the backdrop did not cover the frame"
				% [phase, corner, luma, floor_luma]
			)
			return


func _luma(color: Color) -> float:
	return color.r * 0.2126 + color.g * 0.7152 + color.b * 0.0722


func _make_backdrop() -> ColorRect:
	var backdrop := ColorRect.new()
	backdrop.color = DARK_STAGE
	backdrop.position = Vector2.ZERO
	backdrop.size = Vector2(VIEW_SIZE)
	backdrop.z_as_relative = false
	backdrop.z_index = -100
	return backdrop


func _resolve_output_dir() -> String:
	for argument in OS.get_cmdline_user_args():
		var text := str(argument)
		if text.begins_with("--output-dir="):
			return text.substr("--output-dir=".length())
	return ProjectSettings.globalize_path("res://.godot/codex_artifacts/stage5_hongryun_flame")
