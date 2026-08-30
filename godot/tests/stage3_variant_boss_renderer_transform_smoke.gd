extends SceneTree

const Stage3VariantBossRenderer := preload(
	"res://scripts/stages/stage3/stage3_variant_boss_renderer.gd"
)
const Stage3AliceMirrorPresentation := preload(
	"res://scripts/stages/stage3/stage3_alice_mirror_presentation.gd"
)
const Stage3ActorRenderer := preload("res://scripts/stages/stage3/stage3_actor_renderer.gd")
const BattlePlayfieldEffectsDrawer := preload(
	"res://scripts/core/battle_playfield_effects_drawer.gd"
)
const BattleSceneDrawer := preload("res://scripts/core/battle_scene_drawer.gd")
const LanguageSettingsData := preload("res://scripts/core/language_settings_data.gd")
const LanguageSettingsLocalePolicy := preload(
	"res://scripts/core/language_settings_locale_policy.gd"
)

var failures: Array[String] = []


class MirrorDrawProbe:
	extends Node2D

	var presentation: Object
	var context: Dictionary
	var background_drew := false
	var overlay_drew := false
	var post_drew := false

	func _init(value: Object, draw_context: Dictionary) -> void:
		presentation = value
		context = draw_context

	func _draw() -> void:
		background_drew = bool(presentation.draw_background(self, context))
		presentation.draw_boss_glow(self, context, Vector2.ZERO, false)
		presentation.draw_boss_glow(self, context, Vector2.ZERO, true)
		overlay_drew = bool(presentation.draw_overlay(self, context))
		post_drew = bool(presentation.draw_post_playfield(self, context))


class ImmediatePrewarmRenderer:
	extends RefCounted

	func prewarm_assets_step() -> bool:
		return true


class CountingPrewarmPresentation:
	extends RefCounted

	var step_calls := 0

	func prewarm_assets_step() -> bool:
		step_calls += 1
		return true


class RoutePresentationProbe:
	extends RefCounted

	var overlay_calls := 0
	var post_calls := 0
	var last_ratio := -1.0

	func draw_overlay(_canvas: CanvasItem, context: Dictionary) -> bool:
		overlay_calls += 1
		last_ratio = float(context.get("stage3_alice_mirror_ratio", -1.0))
		return true

	func draw_post_playfield(_canvas: CanvasItem, context: Dictionary) -> bool:
		post_calls += 1
		last_ratio = float(context.get("stage3_alice_mirror_ratio", -1.0))
		return true


class RouteOwner:
	extends RefCounted

	var current_stage := 3
	var stage_boss_variant := "alice"
	var stage3_alice_mirror_active := true


class RouteRegistry:
	extends RefCounted

	var instances: Dictionary = {}

	func get_instance(key: String) -> Object:
		var value: Variant = instances.get(key)
		return value if value is Object else null


class RouteRuntimeRouter:
	extends RefCounted

	var actor_renderer: Object

	func get_instance(_registry: Object, stage: int, role: String) -> Object:
		if stage == 3 and role == "actor_renderer":
			return actor_renderer
		return null


class RoutePlayfieldDrawer:
	extends RefCounted

	var effects_drawer: Object = BattlePlayfieldEffectsDrawer.new()
	var actor_context: Dictionary = {}

	func draw_stage_post_playfield(
		canvas: CanvasItem,
		registry: Object,
		surface: Dictionary
	) -> bool:
		return effects_drawer.draw_stage_post_playfield(
			canvas,
			registry,
			actor_context,
			surface
		)


class ProductionRouteProbe:
	extends Node2D

	var scene_drawer: Object
	var playfield_drawer: Object
	var registry: Object
	var actor_context: Dictionary
	var surface: Dictionary
	var foreground_drew := false

	func _draw() -> void:
		foreground_drew = bool(playfield_drawer.effects_drawer.draw_stage_foreground_overlay(
			self,
			registry,
			{"current_stage": 3},
			actor_context
		))
		scene_drawer._draw_stage_post_playfield_presentation(self, registry, surface)


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_transform_safe_source()
	_verify_ellipse_geometry_sweep()
	await _verify_mirror_presentation_contract()
	if failures.is_empty():
		print("stage3_variant_boss_renderer_transform_smoke: ok")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _verify_transform_safe_source() -> void:
	var source := FileAccess.get_file_as_string(
		"res://scripts/stages/stage3/stage3_variant_boss_renderer.gd"
	)
	var transform_mutator := "draw_set_" + "transform"
	_expect(
		source.find(transform_mutator) < 0,
		"Stage 3 variant boss rendering must never replace its caller-owned transform"
	)
	_expect(
		source.find("draw_colored_polygon(points, color)") >= 0,
		"ellipse fill must use direct playfield-coordinate polygon vertices"
	)
	_expect(
		source.find("Geometry2D.triangulate_polygon(points)") >= 0,
		"ellipse fill must retain the GRT-006 triangulation guard"
	)


func _verify_ellipse_geometry_sweep() -> void:
	var renderer := Stage3VariantBossRenderer.new()
	var radii_cases: Array[Vector2] = [
		Vector2(6.0, 4.0),
		Vector2(42.0, 9.0),
		Vector2(13.0, 27.0),
		Vector2(90.0, 25.0),
	]
	for segments in [24, 32]:
		for radii in radii_cases:
			var points: PackedVector2Array = renderer.build_ellipse_points_for_tests(
				Vector2(380.0, 375.0), radii, segments
			)
			var triangles := Geometry2D.triangulate_polygon(points)
			_expect(
				points.size() == segments,
				"ellipse builder must preserve the declared segment count"
			)
			_expect(
				triangles.size() == (segments - 2) * 3,
				"every Teddy/Alice ellipse must remain fully triangulable"
			)
	var minimum_points: PackedVector2Array = renderer.build_ellipse_points_for_tests(
		Vector2.ZERO, Vector2(12.0, 8.0), 1
	)
	_expect(minimum_points.size() == 3, "ellipse builder must clamp to a valid polygon")
	_expect(
		Geometry2D.triangulate_polygon(minimum_points).size() == 3,
		"minimum ellipse fallback must still triangulate"
	)


func _verify_mirror_presentation_contract() -> void:
	var presentation := Stage3AliceMirrorPresentation.new()
	var deterministic_peer := Stage3AliceMirrorPresentation.new()
	presentation.prewarm_assets()
	deterministic_peer.prewarm_assets()
	_expect(presentation.is_prewarmed(), "Alice mirror presentation must complete its staged prewarm")
	_expect(
		presentation.get_geometry_fingerprint() == deterministic_peer.get_geometry_fingerprint(),
		"fixed presentation seed must produce deterministic overlay geometry"
	)
	_verify_owner_prewarm_route()
	var budget: Dictionary = presentation.get_budget_snapshot()
	_expect(int(budget.get("shards", 0)) == 8, "Alice mirror background must retain eight equivalent shards")
	_expect(int(budget.get("rings", 0)) == 3, "Alice mirror background must retain three central waves")
	_expect(int(budget.get("sparkles", 0)) == 12, "Alice mirror overlay must retain twelve light motes")
	var expected_steady_calls := (
		int(budget.get("vignette_draw_calls", 0))
		+ int(budget.get("edge_plates", 0)) * int(budget.get("edge_plate_layers", 0))
		+ int(budget.get("cracks", 0)) * int(budget.get("crack_layers", 0))
		+ int(budget.get("sparkles", 0)) * int(budget.get("sparkle_layers", 0))
	)
	var expected_activation_calls := (
		expected_steady_calls
		+ int(budget.get("flip_mask_max_draw_calls", 0))
		+ int(budget.get("banner_draw_calls", 0))
		+ int(budget.get("speech_draw_calls", 0))
	)
	_expect(
		int(budget.get("overlay_steady_draw_calls", -1)) == expected_steady_calls,
		"Alice mirror steady overlay budget must be derived from its primitive layers"
	)
	_expect(
		int(budget.get("overlay_activation_draw_calls", -1)) == expected_activation_calls,
		"Alice mirror activation budget must include the mask, banner, and speech layers"
	)
	_expect(
		int(budget.get("overlay_activation_draw_calls", 999)) <= int(budget.get("overlay_draw_call_cap", 0)),
		"Alice mirror activation overlay must stay inside its draw-call budget"
	)
	var flash_start := Stage3AliceMirrorPresentation.get_flip_mask_alpha(0.0)
	var flash_middle := Stage3AliceMirrorPresentation.get_flip_mask_alpha(0.5)
	var flash_sustain := Stage3AliceMirrorPresentation.get_flip_mask_alpha(1.0)
	_expect(flash_start > flash_middle and flash_middle > flash_sustain, "the real mirror ratio must continuously drive the flip-cover fade")
	_expect(is_zero_approx(flash_sustain), "sustained mirror must clear the flip-cover flash")
	_expect(is_equal_approx(Stage3AliceMirrorPresentation.get_boss_glow_intensity(0.0), 40.0), "Alice boss glow pulse must start at intensity 40")
	_expect(is_equal_approx(Stage3AliceMirrorPresentation.get_boss_glow_intensity(PI / 0.24), 80.0), "Alice boss glow pulse must reach intensity 80 on the doubled legacy phase")
	_verify_prewarmed_locale_copy_fits(presentation)
	var inactive_context := {"stage_boss_variant": "alice", "stage3_alice_mirror_active": false}
	_expect(not presentation.draw_background(null, inactive_context), "inactive Alice mirror must not replace the Stage 3 background")
	_expect(not presentation.draw_overlay(null, inactive_context), "inactive Alice mirror must not draw the ultimate overlay")
	_expect(not presentation.draw_post_playfield(null, inactive_context), "inactive Alice mirror must not draw the flip cover or copy")
	var active_context := {
		"current_stage": 3,
		"stage_boss_variant": "alice",
		"stage3_alice_mirror_active": true,
		"stage3_alice_mirror_ratio": 0.5,
		"stage3_alice_mirror_phase": 15.0,
		"stage3_alice_mirror_banner_timer": 0.70,
		"stage3_alice_mirror_speech_timer": 1.80,
		"stage3_alice_mirror_banner_text": "경화수월!",
		"stage3_alice_mirror_speech_text": "경화수월의 경지로 들라..",
		"boss_draw_pos": Vector2(330.0, 25.0),
		"boss_paddle_size": Vector2(100.0, 40.0),
	}
	var probe := MirrorDrawProbe.new(presentation, active_context)
	get_root().add_child(probe)
	probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(probe.background_drew, "active Alice mirror must execute the production background replacement draw")
	_expect(probe.overlay_drew, "active Alice mirror must execute the filled ultimate overlay draw")
	_expect(probe.post_drew, "active Alice mirror must execute the ratio cover and one-shot copy draw")
	probe.queue_free()
	await process_frame
	await _verify_production_route(active_context)
	var presentation_source := FileAccess.get_file_as_string(
		"res://scripts/stages/stage3/stage3_alice_mirror_presentation.gd"
	)
	var hot_start := presentation_source.find("func draw_background")
	var hot_end := presentation_source.find("func _prewarm_font_and_copy")
	var hot_path := presentation_source.substr(hot_start, hot_end - hot_start)
	_expect(not hot_path.contains("_geometry_rng.rand"), "Alice mirror draw hot path must never advance presentation RNG")
	_expect(not hot_path.contains("PackedVector2Array("), "Alice mirror draw hot path must reuse prewarmed packed geometry")
	_expect(not presentation_source.contains("draw_line("), "Alice mirror house overlay must not restore thin line cracks or borders")
	_expect(presentation_source.contains("draw_colored_polygon"), "Alice mirror cracks and edge plates must use filled geometry")
	_expect(presentation_source.contains("get_flip_mask_alpha(ratio)"), "production post-playfield composition must consume the owner mirror ratio")
	var variant_source := FileAccess.get_file_as_string(
		"res://scripts/stages/stage3/stage3_variant_boss_renderer.gd"
	)
	_expect(not variant_source.contains("_draw_alice_mirror"), "legacy thin-line Alice mirror overlay must be removed")
	var playfield_source := FileAccess.get_file_as_string(
		"res://scripts/core/battle_playfield_scene_drawer.gd"
	)
	_expect(
		playfield_source.contains("effects_drawer.draw_stage_foreground_overlay("),
		"the production playfield draw must route the Stage 3 foreground overlay"
	)
	_expect(
		playfield_source.contains("func draw_stage_post_playfield(")
		and playfield_source.contains("effects_drawer.draw_stage_post_playfield("),
		"the production playfield facade must route the post-playfield presentation"
	)


func _verify_owner_prewarm_route() -> void:
	var renderer := Stage3ActorRenderer.new()
	var immediate := ImmediatePrewarmRenderer.new()
	var presentation_probe := CountingPrewarmPresentation.new()
	renderer.playfield_renderer = immediate
	renderer.player_renderer = immediate
	renderer.boss_renderer = immediate
	renderer.variant_boss_renderer = immediate
	renderer.alice_mirror_presentation = presentation_probe
	renderer.skill_effect_renderer = immediate
	renderer.commando_firearm_renderer = immediate
	var completed := false
	for _step in range(16):
		if renderer.prewarm_assets_step():
			completed = true
			break
	_expect(completed, "Stage 3 actor staged prewarm must complete within its declared chunks")
	_expect(
		presentation_probe.step_calls == 1,
		"Stage 3 actor staged prewarm must reach the Alice mirror presentation exactly once"
	)


func _verify_prewarmed_locale_copy_fits(presentation: Object) -> void:
	var fallback_font := ThemeDB.fallback_font
	_expect(fallback_font != null, "fallback font must exist for mirror copy fit proof")
	if fallback_font == null:
		return
	for locale_value in LanguageSettingsLocalePolicy.SUPPORTED_LANGUAGES:
		var locale := str(locale_value)
		var table: Dictionary = LanguageSettingsData.TEXT.get(locale, {})
		var banner := str(table.get("stage3.alice.mirror.banner", ""))
		var banner_size := int(presentation.get_copy_font_size(banner, true))
		_expect(
			fallback_font.get_string_size(
				banner,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1.0,
				banner_size
			).x <= 568.0,
			"mirror banner must fit the prewarmed panel in locale %s" % locale
		)
		for speech_index in range(3):
			var speech := str(table.get(
				"stage3.alice.mirror.speech.%d" % speech_index,
				""
			))
			var speech_size := int(presentation.get_copy_font_size(speech, false))
			_expect(
				fallback_font.get_string_size(
					speech,
					HORIZONTAL_ALIGNMENT_LEFT,
					-1.0,
					speech_size
				).x <= 376.0,
				"mirror speech %d must fit the prewarmed bubble in locale %s"
				% [speech_index, locale]
			)


func _verify_production_route(active_context: Dictionary) -> void:
	var route_presentation := RoutePresentationProbe.new()
	var actor_renderer := Stage3ActorRenderer.new()
	actor_renderer.alice_mirror_presentation = route_presentation
	var playfield_drawer := RoutePlayfieldDrawer.new()
	playfield_drawer.actor_context = active_context
	var runtime_router := RouteRuntimeRouter.new()
	runtime_router.actor_renderer = actor_renderer
	var registry := RouteRegistry.new()
	registry.instances = {
		"battle_playfield_scene_drawer": playfield_drawer,
		"stage_runtime_router": runtime_router,
	}
	var owner := RouteOwner.new()
	var route_probe := ProductionRouteProbe.new()
	route_probe.scene_drawer = BattleSceneDrawer.new()
	route_probe.playfield_drawer = playfield_drawer
	route_probe.registry = registry
	route_probe.actor_context = active_context
	route_probe.surface = {
		"context_owner": owner,
		"render_scale": 1.0,
		"game_offset": Vector2.ZERO,
		"shake_offset": Vector2.ZERO,
	}
	get_root().add_child(route_probe)
	route_probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(route_probe.foreground_drew, "production effects route must reach the Alice foreground overlay")
	_expect(route_presentation.overlay_calls > 0, "production foreground route must call the Stage 3 presentation")
	_expect(route_presentation.post_calls > 0, "production scene post route must call the Stage 3 presentation")
	_expect(
		is_equal_approx(route_presentation.last_ratio, 0.5),
		"production routing must preserve the owner-computed mirror ratio"
	)
	var post_calls_before_inactive := route_presentation.post_calls
	owner.stage3_alice_mirror_active = false
	route_probe.queue_redraw()
	await process_frame
	await process_frame
	_expect(
		route_presentation.post_calls == post_calls_before_inactive,
		"inactive owner state must gate the production post-playfield route"
	)
	route_probe.queue_free()
	await process_frame


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	failures.append(message)
