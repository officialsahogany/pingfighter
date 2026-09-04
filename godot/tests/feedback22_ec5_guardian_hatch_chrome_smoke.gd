extends SceneTree
# expect-zero-object-leaks

const LingpetOverflowChoiceOverlayHost := preload(
	"res://scripts/hud/lingpet_overflow_choice_overlay_host.gd"
)
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const MANIFEST_PATH := (
	"res://assets/ui/hud/guardian_hatch_modal_chrome_imagegen_v1_manifest.json"
)
const RUNTIME_TEXTURE_PATH := (
	"res://assets/ui/hud/guardian_hatch_modal_chrome_imagegen_v1.png"
)
const APPROVED_CANDIDATE_RELATIVE_PATH := (
	"docs/art_candidates/feedback22_guardian_hatch_ui/candidate/"
	+ "guardian_hatch_modal_chrome_imagegen_c03_rev2.png"
)
const EXPECTED_SHA256 := "7268e709ba6b5a3b26bf34de6859c451a60ffa3bdc1e38f88821106aed379049"
const VIEW_SIZE := Vector2(760.0, 750.0)
const REPLACE_VALUE_SAFE_MARGIN := 2.0

var _failures: Array[String] = []


class FakeRuntime:
	extends RefCounted
	var snapshot: Dictionary = {}

	func is_overflow_choice_active() -> bool:
		return true

	func get_overflow_choice_snapshot() -> Dictionary:
		return snapshot.duplicate(true)


class ProbeCanvas:
	extends Node2D
	var host: Object
	var runtime: Object

	func _draw() -> void:
		host.draw(self, runtime, VIEW_SIZE)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var manifest := _load_manifest()
	_verify_asset_identity(manifest)
	_verify_manifest_rect_contract(manifest)
	_verify_production_text_model()
	_verify_registration_lockstep()
	var snapshot := _long_snapshot()
	var promoted_host := LingpetOverflowChoiceOverlayHost.new()
	await _prewarm_host_threaded(promoted_host)
	var promoted_receipt: Dictionary = await _draw_frame_route(promoted_host, snapshot)
	_expect(
		str(promoted_receipt.get("route", ""))
		== LingpetOverflowChoiceOverlayHost.FRAME_ROUTE_TEXTURE,
		"production draw must traverse the prewarmed approved frame texture route"
	)
	_verify_replace_value_metric_seal(promoted_host)
	var fallback_host := LingpetOverflowChoiceOverlayHost.new()
	fallback_host.configure_choice_frame_texture_path_for_tests(
		"res://tests/fixtures/feedback22_ec5_missing_guardian_hatch_chrome.png"
	)
	await _prewarm_host_threaded(fallback_host)
	var fallback_receipt: Dictionary = await _draw_frame_route(fallback_host, snapshot)
	_expect(
		str(fallback_receipt.get("route", ""))
		== LingpetOverflowChoiceOverlayHost.FRAME_ROUTE_PROCEDURAL_FALLBACK,
		"missing texture fixture must reach the existing procedural panel fallback"
	)
	_expect(
		str(fallback_receipt.get("fallback_reason", "")) == "texture_missing",
		"missing texture fixture must retain an explicit fallback reason"
	)
	ProjectResourceLoader.clear_caches()
	if _failures.is_empty():
		print("feedback22_ec5_guardian_hatch_chrome_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _load_manifest() -> Dictionary:
	_expect(FileAccess.file_exists(MANIFEST_PATH), "production hatch chrome manifest must exist")
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	_expect(parsed is Dictionary, "production hatch chrome manifest must parse as a dictionary")
	return parsed as Dictionary if parsed is Dictionary else {}


func _prewarm_host_threaded(host: Object) -> void:
	for _poll_index in range(512):
		if bool(host.prewarm_choice_frame_step_for_tests()):
			return
		await process_frame
	_expect(false, "guardian hatch host threaded prewarm must complete within 512 polls")


func _verify_asset_identity(manifest: Dictionary) -> void:
	_expect(FileAccess.file_exists(RUNTIME_TEXTURE_PATH), "approved hatch chrome runtime texture must exist")
	var candidate_path := ProjectSettings.globalize_path(
		"res://../%s" % APPROVED_CANDIDATE_RELATIVE_PATH
	)
	_expect(FileAccess.file_exists(candidate_path), "approved rev2 c03 candidate must remain auditable")
	var candidate_hash := FileAccess.get_sha256(candidate_path)
	var runtime_hash := FileAccess.get_sha256(RUNTIME_TEXTURE_PATH)
	_expect(candidate_hash == EXPECTED_SHA256, "approved candidate SHA-256 must match the signed handoff")
	_expect(runtime_hash == candidate_hash, "runtime texture must be byte-identical to approved rev2 c03")
	var runtime_record: Dictionary = manifest.get("runtime_texture", {}) as Dictionary
	_expect(str(runtime_record.get("sha256", "")) == runtime_hash, "manifest must pin the runtime SHA-256")
	var image := Image.load_from_file(ProjectSettings.globalize_path(RUNTIME_TEXTURE_PATH))
	_expect(image != null and not image.is_empty(), "approved hatch chrome must decode as an image")
	if image == null or image.is_empty():
		return
	_expect(image.get_size() == Vector2i(1672, 815), "approved hatch chrome dimensions must stay 1672x815")
	var pixel_contract := _measure_pixel_contract(image)
	var alpha_bbox: Rect2i = pixel_contract.get("alpha_bbox", Rect2i()) as Rect2i
	_expect(alpha_bbox == Rect2i(10, 10, 1652, 795), "approved hatch chrome alpha bbox must stay signed")
	for corner in [Vector2i(0, 0), Vector2i(1671, 0), Vector2i(0, 814), Vector2i(1671, 814)]:
		_expect(image.get_pixelv(corner).a <= 0.001, "approved hatch chrome corners must remain transparent")
	_expect(int(pixel_contract.get("visible_magenta", -1)) == 0, "approved hatch chrome must contain no visible magenta")


func _verify_manifest_rect_contract(manifest: Dictionary) -> void:
	var contract: Dictionary = manifest.get("coordinate_contract", {}) as Dictionary
	var source_rects: Dictionary = contract.get("source_rects", {}) as Dictionary
	var preview_rects: Dictionary = contract.get("preview_rects", {}) as Dictionary
	var source_bounds := Rect2(Vector2.ZERO, Vector2(1672.0, 815.0))
	var preview_panel := _rect_from_xyxy(preview_rects.get("panel", []))
	var source_keys := [
		"title_band",
		"guardian_card",
		"replace_button_slot",
		"absorb_button_slot",
		"esc_hint",
	]
	var preview_keys := source_keys.duplicate()
	var measured_source_rects: Array[Rect2] = []
	var measured_preview_rects: Array[Rect2] = []
	for key_value in source_keys:
		var key := str(key_value)
		var rect := _rect_from_xyxy(source_rects.get(key, []))
		_expect(_contains_rect(source_bounds, rect), "source rect must stay inside the approved asset: %s" % key)
		measured_source_rects.append(rect)
	for key_value in preview_keys:
		var key := str(key_value)
		var rect := _rect_from_xyxy(preview_rects.get(key, []))
		_expect(_contains_rect(preview_panel, rect), "preview rect must stay inside the drawn frame: %s" % key)
		measured_preview_rects.append(rect)
	_expect(_pairwise_disjoint(measured_source_rects), "top-level source content windows must not overlap")
	_expect(_pairwise_disjoint(measured_preview_rects), "top-level preview content windows must not overlap")
	var runtime_contract := LingpetOverflowChoiceOverlayHost.get_choice_content_contract_for_tests()
	var manifest_to_runtime := {
		"panel": "panel",
		"title_band": "title_band",
		"guardian_card": "guardian_card",
		"replace_button_slot": "replace_button",
		"absorb_button_slot": "absorb_button",
		"esc_hint": "esc_hint",
	}
	for manifest_key_value in manifest_to_runtime:
		var manifest_key := str(manifest_key_value)
		var runtime_key := str(manifest_to_runtime[manifest_key])
		var expected_rect := _rect_from_xyxy(preview_rects.get(manifest_key, []))
		var actual_rect: Rect2 = runtime_contract.get(runtime_key, Rect2()) as Rect2
		_expect(actual_rect.is_equal_approx(expected_rect), "runtime layout must consume manifest rect: %s" % manifest_key)


func _verify_production_text_model() -> void:
	var host := LingpetOverflowChoiceOverlayHost.new()
	var long_layout := host.get_choice_text_layout_for_tests(VIEW_SIZE, _long_snapshot(), "ko")
	_expect(
		str((long_layout.get("title", {}) as Dictionary).get("text", "")) == "새 수호령 부화",
		"production Korean title must match the approved rev2 preview copy"
	)
	for key_value in long_layout:
		var key := str(key_value)
		var receipt: Dictionary = long_layout[key] as Dictionary
		_expect(
			bool(receipt.get("fits", false)),
			"long-case text must fit its production contract rect: %s receipt=%s" % [key, receipt]
		)
		_expect(
			_contains_rect(
				receipt.get("content_rect", Rect2()) as Rect2,
				receipt.get("draw_bounds", Rect2()) as Rect2
			),
			"production text bounds must stay inside the contract rect: %s" % key
		)
	var size_floors := {
		"incoming_guardian": 24,
		"incoming_skill": 17,
		"replace_title": 24,
		"replace_desc": 14,
		"replace_value": 13,
		"absorb_title": 24,
		"absorb_desc": 15,
	}
	for key_value in size_floors:
		var key := str(key_value)
		var receipt: Dictionary = long_layout.get(key, {}) as Dictionary
		_expect(int(receipt.get("font_size", 0)) >= int(size_floors[key]), "approved Korean text height floor must survive: %s" % key)
	for language in ["ko", "en", "zh", "ja", "es", "pt-BR", "ru"]:
		var localized_layout := host.get_choice_text_layout_for_tests(VIEW_SIZE, _long_snapshot(), language)
		for receipt_value in localized_layout.values():
			var receipt := receipt_value as Dictionary
			_expect(bool(receipt.get("fits", false)), "%s live text must remain inside its contract rect" % language)
	var owner_source := FileAccess.get_file_as_string(
		"res://scripts/hud/lingpet_overflow_choice_overlay_host.gd"
	)
	var draw_start := owner_source.find("func draw(")
	var draw_end := owner_source.find("\nfunc handle_input", draw_start)
	var draw_body := owner_source.substr(draw_start, draw_end - draw_start)
	_expect(draw_body.find("load_texture") < 0 and draw_body.find("load_imported_texture") < 0, "visible draw must not synchronously load the frame")
	_expect(draw_body.find("_draw_choice_frame") >= 0, "production draw must own the approved frame traversal")
	_expect(draw_body.find("_draw_hwangyeok_panel") < 0, "promoted draw must not place a flat panel behind the frame")
	_expect(owner_source.count("ColorRect") == 0, "guardian hatch overlay must create zero ColorRect backing nodes")
	var prewarm_start := owner_source.find("func prewarm_assets_step(")
	var prewarm_end := owner_source.find("\nfunc ", prewarm_start + 1)
	var prewarm_body := owner_source.substr(prewarm_start, prewarm_end - prewarm_start)
	_expect(prewarm_body.find("prewarm_texture_threaded_step") >= 0, "frame must enter through the staged threaded prewarm owner")


func _verify_replace_value_metric_seal(host: Object) -> void:
	var button_receipts: Dictionary = host.get_last_button_receipts_for_tests() as Dictionary
	var replace_button: Dictionary = button_receipts.get("choice_replace", {}) as Dictionary
	var label_rect: Rect2 = replace_button.get("label_rect", Rect2()) as Rect2
	var safe_rect := label_rect.grow(-REPLACE_VALUE_SAFE_MARGIN)
	_expect(label_rect.has_area(), "production UI-007 Replace button must publish its label rect")
	for case_value in [
		{"name": "마리보", "snapshot": _snapshot_with_current_name("마리보")},
		{"name": "파루키라스", "snapshot": _snapshot_with_current_name("파루키라스")},
	]:
		var case := case_value as Dictionary
		var layout: Dictionary = host.get_choice_text_layout_for_tests(
			VIEW_SIZE,
			case.get("snapshot", {}) as Dictionary,
			"ko"
		) as Dictionary
		var receipt: Dictionary = layout.get("replace_value", {}) as Dictionary
		var glyph_metric_rect: Rect2 = receipt.get("glyph_metric_rect", Rect2()) as Rect2
		var metric_height := (
			float(receipt.get("font_ascent", 0.0))
			+ float(receipt.get("font_descent", 0.0))
		)
		_expect(
			is_equal_approx(glyph_metric_rect.size.y, metric_height),
			"Replace name glyph rect must be derived from font ascent+descent: %s"
			% case.get("name", "")
		)
		_expect(
			_contains_rect(safe_rect, glyph_metric_rect),
			(
				"Replace name glyph metrics must keep >=2px inside the UI-007 label rect: "
				+ "%s glyph=%s safe=%s"
			) % [case.get("name", ""), glyph_metric_rect, safe_rect]
		)
	print(
		"[Feedback22EC5MetricSeal] replace_label=%s safe_margin=%.1f safe_rect=%s"
		% [label_rect, REPLACE_VALUE_SAFE_MARGIN, safe_rect]
	)


func _verify_registration_lockstep() -> void:
	var test_path := "res://tests/feedback22_ec5_guardian_hatch_chrome_smoke.gd"
	var ci_source := FileAccess.get_file_as_string("res://../.github/workflows/godot-ci.yml")
	var pre_push_source := FileAccess.get_file_as_string("res://tools/run_pre_push_checks.ps1")
	_expect(ci_source.count(test_path) == 1, "new EC5 smoke must be registered in focused CI exactly once")
	_expect(pre_push_source.count(test_path) == 1, "new EC5 smoke must be registered in pre-push exactly once")


func _draw_frame_route(host: Object, snapshot: Dictionary) -> Dictionary:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(VIEW_SIZE)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var runtime := FakeRuntime.new()
	runtime.snapshot = snapshot
	var canvas := ProbeCanvas.new()
	canvas.host = host
	canvas.runtime = runtime
	viewport.add_child(canvas)
	canvas.queue_redraw()
	await process_frame
	await process_frame
	var receipt: Dictionary = host.get_last_frame_receipt_for_tests()
	viewport.queue_free()
	await process_frame
	return receipt


func _long_snapshot() -> Dictionary:
	return {
		"active": true,
		"pending_pet_id": "nekuring",
		"pending_display_name": "네쿠링",
		"replacement_skill_name": "백골궁수진",
		"replacement_skill_icon_path": "",
		"absorb_only": true,
		"slots": [{"display_name": "파루키라스"}],
		"replacement_guardian": {
			"pet_id": "nekuring",
			"display_name": "네쿠링",
			"art_path": "",
		},
	}


func _snapshot_with_current_name(display_name: String) -> Dictionary:
	var snapshot := _long_snapshot()
	snapshot["slots"] = [{"display_name": display_name}]
	return snapshot


func _measure_pixel_contract(image: Image) -> Dictionary:
	var rgba: Image = image.duplicate()
	rgba.convert(Image.FORMAT_RGBA8)
	var bytes: PackedByteArray = rgba.get_data()
	var width: int = rgba.get_width()
	var minimum: Vector2i = rgba.get_size()
	var maximum := Vector2i(-1, -1)
	var visible_magenta := 0
	for byte_index in range(0, bytes.size(), 4):
		var alpha := int(bytes[byte_index + 3])
		if alpha == 0:
			continue
		var pixel_index: int = int(byte_index / 4)
		var x: int = pixel_index % width
		var y: int = int(pixel_index / width)
		minimum.x = mini(minimum.x, x)
		minimum.y = mini(minimum.y, y)
		maximum.x = maxi(maximum.x, x)
		maximum.y = maxi(maximum.y, y)
		if (
			alpha > 16
			and int(bytes[byte_index]) > 225
			and int(bytes[byte_index + 2]) > 225
			and int(bytes[byte_index + 1]) < 35
		):
			visible_magenta += 1
	return {
		"alpha_bbox": Rect2i(minimum, maximum - minimum + Vector2i.ONE),
		"visible_magenta": visible_magenta,
	}


func _rect_from_xyxy(value: Variant) -> Rect2:
	if not value is Array or (value as Array).size() != 4:
		return Rect2()
	var coords := value as Array
	var position := Vector2(float(coords[0]), float(coords[1]))
	return Rect2(position, Vector2(float(coords[2]), float(coords[3])) - position)


func _contains_rect(outer: Rect2, inner: Rect2) -> bool:
	return (
		outer.has_area()
		and inner.has_area()
		and inner.position.x >= outer.position.x - 0.01
		and inner.position.y >= outer.position.y - 0.01
		and inner.end.x <= outer.end.x + 0.01
		and inner.end.y <= outer.end.y + 0.01
	)


func _pairwise_disjoint(rects: Array[Rect2]) -> bool:
	for left_index in range(rects.size()):
		for right_index in range(left_index + 1, rects.size()):
			if rects[left_index].intersects(rects[right_index]):
				return false
	return true


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
