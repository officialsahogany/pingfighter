@tool
extends Control

var _perf_content_host: RefCounted = preload("res://scripts/core/battle_perf_particle_host_counter.gd").new(self)

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const CharacterSelectVfxMaterial := preload("res://scripts/ui/character_select_vfx_material.gd")
const CrossfadeModel := preload("res://scripts/ui/character_select_backdrop_crossfade_model.gd")

const ASSET_ROOT := "res://assets/ui/character_select_vfx/"
# Slice D (2026-07-21): the 환격전 ink-night backdrop replaces the old city
# art in the same layer slot (texture_layers stays 2). Codex built-in imagegen,
# 1672x941 source -> realesr-animevideov3 x2 -> 1920x1080 runtime; source kept
# as *_source_1672.png and historical assets retained as rollback references.
const DEEP_BACKPLATE_PATH := ASSET_ROOT + "character_select_city_backdrop_imagegen_v1.png"
# Character-specific dark-zone-safe 환격전 environments. Han Miryang keeps
# the master ink-night scene; unknown ids fall back to it via the getter.
const BACKPLATE_PATHS := {
	"ufo_player": ASSET_ROOT + "character_select_city_backdrop_imagegen_v1.png",
	"soldier": ASSET_ROOT + "character_select_backdrop_horan_sangun_imagegen_v2.png",
	"viper": ASSET_ROOT + "character_select_backdrop_serin_shadow_imagegen_v2.png",
	"blacksmith": ASSET_ROOT + "character_select_city_backdrop_kohaku_imagegen_v1.png",
	"optimus": ASSET_ROOT + "character_select_city_backdrop_io_imagegen_v1.png",
	"yeonhwa": ASSET_ROOT + "character_select_backdrop_yeonhwa_lotus_imagegen_v1.png",
}
const PARTICLE_PETAL_PATH := ASSET_ROOT + "character_select_plum_petal.svg"
# Rail holo-stage stills — RETIRED from the live draw (2026-07-04 사용자
# 디렉션: 정적 원형 장식 → 상승 랩 에너지로 교체). PNGs stay on disk as
# rollback references; not prewarmed, not wired.

# 2026-07-21 환격전 pass: restrained gold/dancheong line rings replace the
# per-character cyber holograms. The five textures share a center-clear,
# radially balanced language so the slow continuous rotation cannot seam-pop.
# 링을 통째로 끄고 싶은 캐릭터를 여기 넣는다(빈 경로 -> 레이어 미드로우).
# 한미량은 2026-07-29 실루엣 간섭 우려로 잠시 비활성했다가, 라투디 pristine 재제작으로
# 실루엣이 또렷해진 뒤 2026-07-30 다시 활성화했다.
const MANDALA_DISABLED_CHARACTERS: Array[String] = []

const MANDALA_PATHS := {
	"ufo_player": ASSET_ROOT + "character_select_mandala_ufo_player.png",
	"soldier": ASSET_ROOT + "character_select_mandala_soldier.png",
	"viper": ASSET_ROOT + "character_select_mandala_viper.png",
	"blacksmith": ASSET_ROOT + "character_select_mandala_blacksmith.png",
	"optimus": ASSET_ROOT + "character_select_mandala_optimus.png",
	"yeonhwa": ASSET_ROOT + "character_select_mandala_yeonhwa_lotus_imagegen_v1.png",
}

const PARTICLE_FIXED_FPS := 30
const CONFIRM_DECAY_SECONDS := 0.42
# 피드백30-10(2026-09-19): 주인공을 바꾸면 배경판이 즉시 갈리지 않고 이전 배경 위로 새 배경이 천천히 스며든다.
# 코덱스 리뷰 P2(2026-09-19): 진행 중 재선택은 "지금 보이는 합성" 을 출발점으로 삼고(판 최대 4장의 누적 가중치 모델),
# 완료 순간 옛 판의 알파는 정확히 0 이라 밝기가 튀지 않는다. 배경판·문양 고리 모두 같은 모델을 쓴다.
const BACKDROP_CROSSFADE_SECONDS := 1.1
const BACKPLATE_TARGET_ALPHA := 0.88
const MANDALA_TARGET_ALPHA := 0.32
const HOVER_ALPHA_LIFT := 0.08

var _character_id: String = ""
var _active: bool = false
var _elapsed: float = 0.0
var _hover_target: float = 0.0
var _hover_amount: float = 0.0
var _confirm_amount: float = 0.0
var _look_offset: Vector2 = Vector2.ZERO
# Slice H: when the host runs fullscreen, character-anchored layers (mandala,
# motes) center on this stage rect (the hero preview area in host-local
# coords) while the backplate/backgrounds keep covering the full host.
var _stage_rect := Rect2()

var _background_outer_rect: ColorRect = null
var _background_inner_rect: ColorRect = null
var _confirm_flash_rect: ColorRect = null
# 배경판·문양 고리 판 풀(아래 → 위, 자식 순서 = 그리는 순서). 텍스처 배정은 누적 가중치 모델이 정한다.
var _backplate_rects: Array[TextureRect] = []
var _mandala_rects: Array[TextureRect] = []
var _backplate_stack: RefCounted = CrossfadeModel.new()
var _mandala_stack: RefCounted = CrossfadeModel.new()
var _mote_particles: GPUParticles2D = null
var _mote_process_material: ParticleProcessMaterial = null

var _additive_canvas_material: CanvasItemMaterial = null


static func get_vfx_texture_paths() -> Array[String]:
	var paths: Array[String] = [PARTICLE_PETAL_PATH]
	for character_id in BACKPLATE_PATHS:
		paths.append(str(BACKPLATE_PATHS[character_id]))
	for character_id in MANDALA_PATHS:
		paths.append(str(MANDALA_PATHS[character_id]))
	return paths


static func get_backplate_texture_path(character_id: String) -> String:
	return str(BACKPLATE_PATHS.get(character_id, DEEP_BACKPLATE_PATH))


static func get_mandala_texture_path(character_id: String) -> String:
	# 비활성 캐릭터는 빈 경로 — _load_vfx_texture가 null로 처리해 레이어가 그려지지 않는다.
	if character_id in MANDALA_DISABLED_CHARACTERS:
		return ""
	return str(MANDALA_PATHS.get(character_id, MANDALA_PATHS["ufo_player"]))


static func prewarm_materials() -> void:
	CharacterSelectVfxMaterial.prewarm()


static func build_pipeline_status() -> Dictionary:
	prewarm_materials()
	return {
		"texture_paths": get_vfx_texture_paths(),
		"material_family_ready": true,
		"character_presets": MANDALA_PATHS.keys(),
	}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	visible = false
	_build_layers()
	var resized_callback := Callable(self, "_on_resized")
	if not is_connected("resized", resized_callback):
		connect("resized", resized_callback)
	set_process(false)


func _exit_tree() -> void:
	var resized_callback := Callable(self, "_on_resized")
	if is_connected("resized", resized_callback):
		disconnect("resized", resized_callback)
	clear_runtime_state()
	_release_layer_resources()


func set_character(character_data: Dictionary) -> void:
	var next_id := str(character_data.get("id", character_data.get("character_id", "")))
	if next_id == "":
		set_active(false)
		return
	_build_layers()
	var changed := next_id != _character_id
	_character_id = next_id
	_apply_particle_palette()
	if changed and _mote_particles != null:
		_mote_particles.emitting = false
		_mote_particles.restart()
	# 활성 중 다른 주인공으로 바뀌면 교차 페이드(지금 보이는 합성이 출발점), 첫 진입은 즉시.
	_apply_texture_assets(changed and _active)
	set_active(true)
	_layout_layers()
	_update_runtime_uniforms()


func set_hover_amount(value: float) -> void:
	_hover_target = clampf(value, 0.0, 1.0)
	if _active:
		set_process(true)


func set_look_offset(value: Vector2) -> void:
	_look_offset = value
	_update_runtime_uniforms()


func set_interaction_state(hover_amount: float, click_flash: float, active: bool) -> void:
	set_hover_amount(hover_amount)
	if click_flash > 0.01:
		_confirm_amount = maxf(_confirm_amount, clampf(click_flash, 0.0, 1.0) * 0.34)
	set_active(active or _character_id != "")


func play_confirm(config: Dictionary = {}) -> void:
	_build_layers()
	_confirm_amount = maxf(_confirm_amount, float(config.get("amount", 1.0)))
	_hover_target = maxf(_hover_target, 0.65)
	set_active(true)
	if _mote_particles != null:
		_mote_particles.restart()
		_mote_particles.emitting = true
	_update_runtime_uniforms()


func set_active(value: bool) -> void:
	_active = value
	visible = value
	if not value:
		_hover_target = 0.0
		_hover_amount = 0.0
		_confirm_amount = 0.0
		if _mote_particles != null:
			_mote_particles.emitting = false
		set_process(false)
		_update_runtime_uniforms()
		return
	if _character_id != "":
		_build_layers()
		if _mote_particles != null:
			_mote_particles.emitting = true
		set_process(true)


func clear_runtime_state() -> void:
	_active = false
	_character_id = ""
	_hover_target = 0.0
	_hover_amount = 0.0
	_confirm_amount = 0.0
	_look_offset = Vector2.ZERO
	visible = false
	if _mote_particles != null:
		_mote_particles.emitting = false
	_backplate_stack = CrossfadeModel.new()
	_mandala_stack = CrossfadeModel.new()
	set_process(false)
	_update_runtime_uniforms()


func _release_layer_resources() -> void:
	if _mote_particles != null:
		_mote_particles.emitting = false
		_mote_particles.texture = null
		_mote_particles.material = null
		_mote_particles.process_material = null
	if _mote_process_material != null:
		_mote_process_material.color_ramp = null
		_mote_process_material.scale_curve = null
	if _confirm_flash_rect != null:
		_confirm_flash_rect.material = null
	for plate in _backplate_rects + _mandala_rects:
		if plate != null and is_instance_valid(plate):
			plate.texture = null
			plate.material = null
	_backplate_stack = CrossfadeModel.new()
	_mandala_stack = CrossfadeModel.new()
	_mote_process_material = null
	_additive_canvas_material = null
	_free_layer_node(_background_outer_rect)
	_free_layer_node(_background_inner_rect)
	_free_layer_node(_mote_particles)
	_free_layer_node(_confirm_flash_rect)
	for plate in _backplate_rects + _mandala_rects:
		_free_layer_node(plate)
	_backplate_rects.clear()
	_mandala_rects.clear()
	_mote_particles = null
	_confirm_flash_rect = null
	_background_outer_rect = null
	_background_inner_rect = null
	CharacterSelectVfxMaterial.clear_caches()


func _free_layer_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() == self:
		remove_child(node)
	node.free()


func get_runtime_status() -> Dictionary:
	return {
		"active": _active,
		"visible": visible,
		"character_id": _character_id,
		"clip_contents": clip_contents,
		"process_enabled": is_processing(),
		"hover_amount": _hover_amount,
		"confirm_amount": _confirm_amount,
		"look_offset": _look_offset,
		"gpu_particle_layers": 1 if _mote_particles != null else 0,
		"particles_emitting": _mote_particles != null and _mote_particles.emitting,
		"particle_style": "plum_petals",
		"particle_texture": PARTICLE_PETAL_PATH,
		"mandala_position": _top_mandala_rect().position if _top_mandala_rect() != null else Vector2.ZERO,
		"mandala_rotation": _top_mandala_rect().rotation if _top_mandala_rect() != null else 0.0,
		"mandala_scale": _top_mandala_rect().scale if _top_mandala_rect() != null else Vector2.ONE,
		"texture_layers": _get_texture_layer_count(),
		"backdrop_crossfade": crossfade_progress(),
		"previous_backplate_visible": _active and _backplate_stack.is_crossfading(),
		"backdrop_plate_count": _backplate_stack.plate_count(),
		"backdrop_plate_weights": _backplate_stack.effective_weights(),
		"backdrop_plate_alphas": _backplate_stack.plate_alphas(_backplate_coverage()),
		"backdrop_coverage": CrossfadeModel.total_coverage(_backplate_stack.plate_alphas(_backplate_coverage())),
		"mandala_plate_count": _mandala_stack.plate_count(),
	}


func get_layer_rects() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for node in [_confirm_flash_rect]:
		var control := node as Control
		if control != null and control.visible:
			rects.append(Rect2(control.position, control.size))
	return rects


func _process(delta: float) -> void:
	if not _active:
		return
	_elapsed += maxf(delta, 0.0)
	_backplate_stack.advance(delta, BACKDROP_CROSSFADE_SECONDS)
	_mandala_stack.advance(delta, BACKDROP_CROSSFADE_SECONDS)
	var hover_step: float = clampf(delta * 8.0, 0.0, 1.0)
	_hover_amount = lerpf(_hover_amount, _hover_target, hover_step)
	if _confirm_amount > 0.0:
		_confirm_amount = maxf(0.0, _confirm_amount - delta / CONFIRM_DECAY_SECONDS)
	_update_runtime_uniforms()


func _on_resized() -> void:
	_layout_layers()
	_update_runtime_uniforms()


func _build_layers() -> void:
	if _mote_particles != null and is_instance_valid(_mote_particles):
		return
	CharacterSelectVfxMaterial.prewarm()
	_additive_canvas_material = CharacterSelectVfxMaterial.build_additive_canvas_material()

	_background_outer_rect = ColorRect.new()
	_background_outer_rect.name = "BackdropBase"
	_background_outer_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background_outer_rect.color = Color(0.018, 0.020, 0.034, 0.98)
	_background_outer_rect.z_index = -6
	add_child(_background_outer_rect)

	_background_inner_rect = ColorRect.new()
	_background_inner_rect.name = "BackdropInner"
	_background_inner_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_background_inner_rect.color = Color(0.026, 0.032, 0.052, 0.92)
	_background_inner_rect.z_index = -5
	add_child(_background_inner_rect)

	# 판 풀은 부트에서 한 번 만든다(교체 시 노드 생성 없음). 아래 → 위 = 자식 순서(같은 z).
	_backplate_rects.clear()
	_mandala_rects.clear()
	for plate_index in range(CrossfadeModel.MAX_PLATES):
		var backplate := _build_texture_layer("DeepBackplate%d" % plate_index, "", null, -4)
		# The 16:9 themed backdrop must cover-crop into the preview rect (~1.33 on
		# desktop) — the shared STRETCH_SCALE default would squash the composition.
		backplate.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		_backplate_rects.append(backplate)
	for plate_index in range(CrossfadeModel.MAX_PLATES):
		_mandala_rects.append(_build_texture_layer("CharacterMandala%d" % plate_index, "", null, -3))

	_confirm_flash_rect = ColorRect.new()
	_confirm_flash_rect.name = "ConfirmFlashTint"
	_confirm_flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_confirm_flash_rect.color = Color.WHITE
	_confirm_flash_rect.material = _additive_canvas_material
	_confirm_flash_rect.visible = false
	_confirm_flash_rect.z_index = 4
	add_child(_confirm_flash_rect)

	_mote_process_material = _build_mote_process_material()
	_mote_particles = GPUParticles2D.new()
	_mote_particles.name = "PlumPetalParticles"
	_mote_particles.amount = 28
	_mote_particles.amount_ratio = 0.56
	_mote_particles.lifetime = 5.2
	_mote_particles.preprocess = 1.0
	_mote_particles.one_shot = false
	_mote_particles.explosiveness = 0.0
	_mote_particles.randomness = 0.74
	_mote_particles.fixed_fps = PARTICLE_FIXED_FPS
	_mote_particles.local_coords = true
	_mote_particles.texture = _load_vfx_texture(PARTICLE_PETAL_PATH)
	# Petals use ordinary alpha blending. The old additive material made every
	# particle read as a cyan light mote regardless of the source silhouette.
	_mote_particles.material = null
	_mote_particles.process_material = _mote_process_material
	_mote_particles.emitting = false
	_mote_particles.z_index = 5
	add_child(_mote_particles)

	_apply_particle_palette()
	_apply_texture_assets()
	_layout_layers()
	_update_runtime_uniforms()


func _apply_particle_palette() -> void:
	if _mote_process_material == null:
		return
	var palette := CharacterSelectVfxMaterial.get_palette(_character_id)
	var primary: Color = palette["primary"]
	_mote_process_material.color = Color.WHITE
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1.0, 0.86, 0.88, 0.0))
	gradient.set_color(1, Color(0.94, 0.60, 0.68, 0.0))
	gradient.add_point(0.14, Color(1.0, 0.94, 0.92, 0.92))
	gradient.add_point(0.68, Color(0.98, 0.70, 0.76, 0.78))
	var gradient_texture := GradientTexture1D.new()
	gradient_texture.gradient = gradient
	_mote_process_material.color_ramp = gradient_texture
	if _confirm_flash_rect != null:
		_confirm_flash_rect.color = Color(primary.r, primary.g, primary.b, 0.0)


# crossfade=true: 지금 보이는 합성을 얼려 옛 판으로 두고 새 판을 위에 올린다. false: 즉시 교체(첫 진입·비활성).
func _apply_texture_assets(crossfade: bool = false) -> void:
	var backplate_texture := _load_vfx_texture(get_backplate_texture_path(_character_id))
	var mandala_texture := _load_vfx_texture(get_mandala_texture_path(_character_id))
	if crossfade:
		_backplate_stack.switch_to(backplate_texture)
		_mandala_stack.switch_to(mandala_texture)
	else:
		_backplate_stack.begin(backplate_texture)
		_mandala_stack.begin(mandala_texture)
	_assign_plate_textures()


# 모델의 판 순서대로 풀 노드에 텍스처를 배정한다(남는 노드는 비운다). 매 프레임 불러도 배정이 같으면 아무것도 안 한다.
func _assign_plate_textures() -> void:
	_assign_stack_textures(_backplate_stack, _backplate_rects)
	_assign_stack_textures(_mandala_stack, _mandala_rects)


func _assign_stack_textures(stack: RefCounted, plates: Array[TextureRect]) -> void:
	var stack_textures: Array = stack.get("textures")
	for index in range(plates.size()):
		var plate := plates[index]
		if plate == null or not is_instance_valid(plate):
			continue
		var wanted: Texture2D = stack_textures[index] if index < stack_textures.size() else null
		if plate.texture != wanted:
			plate.texture = wanted


func _top_mandala_rect() -> TextureRect:
	var count: int = _mandala_stack.plate_count()
	if count <= 0 or count > _mandala_rects.size():
		return null
	return _mandala_rects[count - 1]


func _backplate_coverage() -> float:
	return clampf(BACKPLATE_TARGET_ALPHA + _hover_amount * HOVER_ALPHA_LIFT, 0.0, 1.0)


func _mandala_coverage() -> float:
	return clampf(MANDALA_TARGET_ALPHA + _hover_amount * HOVER_ALPHA_LIFT, 0.0, 1.0)


func set_stage_rect(rect: Rect2) -> void:
	if _stage_rect.is_equal_approx(rect):
		return
	_stage_rect = rect
	_layout_layers()


# 교차 페이드 진행도(0..1, smoothstep). 첫 진입·비활성·완료는 1.
func crossfade_progress() -> float:
	return CrossfadeModel.crossfade_curve(float(_backplate_stack.progress))


func is_backdrop_crossfading() -> bool:
	return _active and bool(_backplate_stack.is_crossfading())


func _resolved_stage_rect() -> Rect2:
	if _stage_rect.has_area():
		return _stage_rect
	return Rect2(Vector2.ZERO, size)


func _layout_layers() -> void:
	var view_size := size
	if view_size.x <= 1.0 or view_size.y <= 1.0:
		return
	var stage := _resolved_stage_rect()
	if _background_outer_rect != null:
		_background_outer_rect.position = Vector2.ZERO
		_background_outer_rect.size = view_size
	if _background_inner_rect != null:
		_background_inner_rect.position = Vector2.ZERO
		_background_inner_rect.size = view_size
	for backplate in _backplate_rects:
		if backplate != null and is_instance_valid(backplate):
			backplate.size = view_size * 1.036
	# Sized past the bust-up art so the ring reads around the character
	# instead of hiding behind it (2026-07-04 사용자 피드백).
	var mandala_side: float = min(stage.size.x * 1.02, stage.size.y * 0.90)
	for mandala in _mandala_rects:
		if mandala != null and is_instance_valid(mandala):
			mandala.size = Vector2(mandala_side, mandala_side)
			mandala.pivot_offset = mandala.size * 0.5
	if _confirm_flash_rect != null:
		_confirm_flash_rect.position = Vector2.ZERO
		_confirm_flash_rect.size = view_size
	if _mote_particles != null:
		_mote_particles.position = stage.position + Vector2(stage.size.x * 0.5, stage.size.y * 0.62)
		_mote_particles.visibility_rect = Rect2(
			Vector2(-stage.size.x * 0.52, -stage.size.y * 0.58),
			Vector2(stage.size.x * 1.04, stage.size.y * 0.92)
		)
	if _mote_process_material != null:
		_mote_process_material.emission_box_extents = Vector3(stage.size.x * 0.42, stage.size.y * 0.34, 0.0)


func _update_runtime_uniforms() -> void:
	var confirm_curve: float = _confirm_amount * _confirm_amount
	var palette := CharacterSelectVfxMaterial.get_palette(_character_id)
	var primary: Color = palette["primary"]
	var view_size := size
	var drift := Vector2(
		sin(_elapsed * 0.31) * view_size.x * 0.008,
		cos(_elapsed * 0.27 + 0.8) * view_size.y * 0.006
	) + _look_offset * 0.10
	_assign_plate_textures()
	# The themed backdrop is authored dark with a baked haze/vignette; run it
	# near-opaque so the room reads as space instead of a faint texture.
	# 피드백30-10 + 코덱스 리뷰 P2: 판마다의 알파는 누적 가중치 모델이 정한다 — 총 덮임률은 언제나 목표(0.88 + 호버)라
	# 진행 중 재선택에도, 완료 순간 옛 판을 비워도 밝기가 튀지 않는다.
	var backplate_alphas: Array[float] = _backplate_stack.plate_alphas(_backplate_coverage())
	for index in range(_backplate_rects.size()):
		var backplate := _backplate_rects[index]
		if backplate == null or not is_instance_valid(backplate):
			continue
		var alpha: float = backplate_alphas[index] if index < backplate_alphas.size() else 0.0
		backplate.visible = _active and alpha > 0.0 and backplate.texture != null
		backplate.position = -view_size * 0.018 + drift
		backplate.modulate = Color(1.0, 1.0, 1.0, alpha)
	var stage := _resolved_stage_rect()
	var mandala_alphas: Array[float] = _mandala_stack.plate_alphas(_mandala_coverage())
	var mandala_drift := drift * 0.36
	var mandala_pulse: float = 1.0 + sin(_elapsed * 1.05) * 0.010 + _hover_amount * 0.018
	for index in range(_mandala_rects.size()):
		var mandala := _mandala_rects[index]
		if mandala == null or not is_instance_valid(mandala):
			continue
		var alpha: float = mandala_alphas[index] if index < mandala_alphas.size() else 0.0
		mandala.visible = _active and alpha > 0.0 and mandala.texture != null
		mandala.position = stage.position + Vector2((stage.size.x - mandala.size.x) * 0.5, stage.size.y * 0.045) - mandala_drift
		mandala.rotation = _elapsed * 0.030
		mandala.scale = Vector2(mandala_pulse, mandala_pulse)
		mandala.modulate = Color(1.0, 1.0, 1.0, alpha)
	if _confirm_flash_rect != null:
		_confirm_flash_rect.visible = confirm_curve > 0.002
		_confirm_flash_rect.modulate = Color(primary.r, primary.g, primary.b, confirm_curve * 0.13)
	if _mote_particles != null:
		_mote_particles.visible = _active
		_mote_particles.emitting = _active
		_mote_particles.amount_ratio = clampf(0.38 + _hover_amount * 0.28 + confirm_curve * 0.34, 0.0, 1.0)


func _build_mote_process_material() -> ParticleProcessMaterial:
	var process_material := ParticleProcessMaterial.new()
	process_material.direction = Vector3(0.0, -1.0, 0.0)
	process_material.spread = 26.0
	process_material.gravity = Vector3(0.0, -2.5, 0.0)
	process_material.initial_velocity_min = 10.0
	process_material.initial_velocity_max = 20.0
	process_material.damping_min = 0.35
	process_material.damping_max = 1.25
	process_material.angular_velocity_min = -72.0
	process_material.angular_velocity_max = 72.0
	process_material.scale_min = 0.18
	process_material.scale_max = 0.34
	process_material.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	process_material.emission_box_extents = Vector3(260.0, 220.0, 0.0)
	var scale_curve := Curve.new()
	scale_curve.add_point(Vector2(0.0, 0.0))
	scale_curve.add_point(Vector2(0.22, 0.86))
	scale_curve.add_point(Vector2(0.72, 0.64))
	scale_curve.add_point(Vector2(1.0, 0.0))
	var scale_curve_texture := CurveTexture.new()
	scale_curve_texture.curve = scale_curve
	process_material.scale_curve = scale_curve_texture
	return process_material


func _build_texture_layer(layer_name: String, texture_path: String, layer_material: Material, layer_z_index: int) -> TextureRect:
	var rect := TextureRect.new()
	rect.name = layer_name
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture = _load_vfx_texture(texture_path)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.material = layer_material
	rect.visible = false
	rect.z_index = layer_z_index
	add_child(rect)
	return rect


func _get_texture_layer_count() -> int:
	var count := 0
	if not _backplate_rects.is_empty():
		count += 1
	if not _mandala_rects.is_empty():
		count += 1
	return count


func _load_vfx_texture(path: String) -> Texture2D:
	if path == "":
		return null
	return ProjectResourceLoader.load_imported_texture(
		path,
		"Missing character-select VFX texture: %s",
		"Failed to load character-select VFX texture: %s"
	)
