extends SceneTree

# Production-path seal for the Guardian Spring portrait renderer owner.
#
# The node-modal draw context is intentionally cache-only. A cleared production
# registry must therefore be repopulated by an entry/prewarm owner before the
# first Guardian Spring capsule frame. This test keeps both halves of the
# incident observable: the empty-registry context and teal fallback, followed
# by the owner-driven context and real portrait draw.

const GameplayModuleRegistry := preload(
	"res://scripts/resources/gameplay_module_registry.gd"
)
const LingpetCatalog := preload("res://scripts/lingpet/lingpet_catalog.gd")
const TowerAscentFlowOwner := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_owner.gd"
)
const TowerAscentFlowRenderer := preload(
	"res://scripts/tower_ascent/tower_ascent_flow_renderer.gd"
)

const VIEW_SIZE := Vector2i(320, 260)
const CAPSULE_RECT := Rect2(Vector2(80.0, 30.0), Vector2(160.0, 200.0))
const PREWARM_FRAME_GUARD := 1800

var _failures: Array[String] = []


class NoFallbackPortraitRenderer:
	extends RefCounted

	func draw_guardian_portrait(
		_canvas: CanvasItem,
		_pet_id: String,
		_rect: Rect2,
		_alpha: float = 1.0,
		_active: bool = true
	) -> bool:
		return true


class CapsuleDrawProbe:
	extends Node2D

	var renderer := TowerAscentFlowRenderer.new(false)
	var render_context: Dictionary = {}
	var pet_id := ""
	var capsule_texture: Texture2D = null
	var observations: Array[Dictionary] = []

	func _ready() -> void:
		renderer.set_guardian_spring_capsule_draw_observer_for_tests(
			Callable(self, "_record_capsule_draw")
		)

	func _record_capsule_draw(
		observed_pet_id: String,
		icon_renderer_missing: bool,
		portrait_drawn: bool,
		fallback_drawn: bool
	) -> void:
		observations.append({
			"pet_id": observed_pet_id,
			"icon_renderer_missing": icon_renderer_missing,
			"portrait_drawn": portrait_drawn,
			"fallback_drawn": fallback_drawn,
		})

	func _draw() -> void:
		renderer.call(
			"_draw_guardian_spring_capsules",
			self,
			{
				"actions": [{
					"enabled": true,
					"payload": {
						"operation": "first_pick",
						"pet_id": pet_id,
					},
				}],
				"action_rects": [CAPSULE_RECT],
				"selected_index": -1,
				"hovered_index": -1,
				"content_scale": 1.0,
			},
			{},
			capsule_texture,
			render_context
		)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	await _verify_empty_registry_then_owned_prewarm()
	await process_frame
	await process_frame
	_finish()


func _verify_empty_registry_then_owned_prewarm() -> void:
	var pet_id := _first_portrait_pet_id()
	_expect(not pet_id.is_empty(), "catalog must expose a guardian with cutin_art")
	if pet_id.is_empty():
		return

	var registry := GameplayModuleRegistry.new()
	registry.clear_instances()
	var flow := TowerAscentFlowOwner.new()
	flow.set("_active_registry", registry)
	var empty_context: Dictionary = flow.get_node_modal_render_context()
	var empty_keys: Array[String] = []
	for key in ["card_renderer", "icon_renderer", "active_item_hud_visuals"]:
		if empty_context.get(key, null) == null:
			empty_keys.append(key)
	_expect(
		empty_keys == ["card_renderer", "icon_renderer", "active_item_hud_visuals"],
		"a cleared production registry must expose all three node-modal cache misses"
	)

	var fallback_capture := await _capture_capsule(empty_context, pet_id)
	var fallback_image: Image = fallback_capture.get("image", null)
	var fallback_observation := _last_observation(fallback_capture)
	_expect(
		bool(fallback_observation.get("icon_renderer_missing", false))
		and not bool(fallback_observation.get("portrait_drawn", true))
		and bool(fallback_observation.get("fallback_drawn", false)),
		"the empty production context must reach the capsule's teal fallback branch"
	)
	var suppressed_context := {
		"icon_renderer": NoFallbackPortraitRenderer.new(),
	}
	var suppressed_capture := await _capture_capsule(suppressed_context, pet_id)
	var suppressed_image: Image = suppressed_capture.get("image", null)
	var fallback_delta := _difference_count(
		fallback_image,
		suppressed_image,
		_portrait_sample_rect()
	)
	print(
		"guardian_spring_portrait_render_context_smoke: "
		+ "diagnostic icon_renderer_null=%s fallback_branch=%s fallback_delta=%d"
		% [
			str(empty_context.get("icon_renderer", null) == null),
			str(fallback_observation.get("fallback_drawn", false)),
			fallback_delta,
		]
	)

	if not flow.has_method("begin_node_modal_render_module_prewarm"):
		_expect(false, "node-modal entry/prewarm owner is missing")
		return

	# Drive the production selective-update owner rather than calling the helper
	# directly. The entry path creates the modules; selective update only advances
	# the already-owned asset warmup before route/modal drawing.
	flow.call("begin_node_modal_render_module_prewarm", registry)
	flow.set("_active", true)
	var prewarm_done := false
	for _frame_index in range(PREWARM_FRAME_GUARD):
		flow.update_selective(0.0)
		if bool(flow.call("is_node_modal_render_context_ready")):
			prewarm_done = true
			break
		await process_frame
	_expect(prewarm_done, "node-modal renderer prewarm owner must complete within the frame guard")
	if not prewarm_done:
		return

	var owned_context: Dictionary = flow.get_node_modal_render_context()
	for key in ["card_renderer", "icon_renderer", "active_item_hud_visuals"]:
		_expect(
			owned_context.get(key, null) != null,
			"node-modal owner must populate cached module: %s" % key
		)
	var owned_capture := await _capture_capsule(owned_context, pet_id)
	var owned_image: Image = owned_capture.get("image", null)
	var owned_observation := _last_observation(owned_capture)
	_expect(
		not bool(owned_observation.get("icon_renderer_missing", true))
		and bool(owned_observation.get("portrait_drawn", false))
		and not bool(owned_observation.get("fallback_drawn", true)),
		"the owner-warmed production context must draw the portrait without fallback"
	)
	var repaired_delta := _difference_count(
		fallback_image,
		owned_image,
		_portrait_sample_rect()
	)
	if RenderingServer.get_rendering_device() != null:
		_expect(
			repaired_delta > 24,
			"the Vulkan capture must replace the teal capsule fallback with portrait pixels"
	)

	flow.set("_active", false)
	registry.clear_instances()


func _capture_capsule(context: Dictionary, pet_id: String) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = VIEW_SIZE
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var probe := CapsuleDrawProbe.new()
	probe.render_context = context
	probe.pet_id = pet_id
	probe.capsule_texture = _transparent_texture()
	viewport.add_child(probe)
	probe.queue_redraw()
	for _frame_index in range(3):
		await process_frame
	var image: Image = null
	if RenderingServer.get_rendering_device() != null:
		image = viewport.get_texture().get_image()
	var observations := probe.observations.duplicate(true)
	viewport.queue_free()
	return {
		"image": image,
		"observations": observations,
	}


func _last_observation(capture: Dictionary) -> Dictionary:
	var observations_value: Variant = capture.get("observations", [])
	if not observations_value is Array or observations_value.is_empty():
		return {}
	var observation_value: Variant = observations_value.back()
	return observation_value as Dictionary if observation_value is Dictionary else {}


func _transparent_texture() -> Texture2D:
	var image := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	return ImageTexture.create_from_image(image)


func _portrait_sample_rect() -> Rect2i:
	var portrait_rect := Rect2(
		CAPSULE_RECT.position + Vector2(CAPSULE_RECT.size.x * 0.26, CAPSULE_RECT.size.y * 0.24),
		Vector2(CAPSULE_RECT.size.x * 0.48, CAPSULE_RECT.size.y * 0.52)
	)
	return Rect2i(portrait_rect)


func _difference_count(first: Image, second: Image, rect: Rect2i) -> int:
	if first == null or second == null or first.is_empty() or second.is_empty():
		return 0
	if first.get_size() != second.get_size():
		return 0
	var clipped := rect.intersection(Rect2i(Vector2i.ZERO, first.get_size()))
	var changed := 0
	for y in range(clipped.position.y, clipped.end.y, 2):
		for x in range(clipped.position.x, clipped.end.x, 2):
			var a := first.get_pixel(x, y)
			var b := second.get_pixel(x, y)
			var delta := (
				absf(a.r - b.r)
				+ absf(a.g - b.g)
				+ absf(a.b - b.b)
				+ absf(a.a - b.a)
			)
			if delta > 0.05:
				changed += 1
	return changed


func _first_portrait_pet_id() -> String:
	for pet_id_value in LingpetCatalog.get_debug_pet_ids():
		var pet_id := str(pet_id_value)
		if not str(LingpetCatalog.get_visual_path(pet_id, "cutin_art")).is_empty():
			return pet_id
	return ""


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)


func _finish() -> void:
	if _failures.is_empty():
		print("guardian_spring_portrait_render_context_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)
