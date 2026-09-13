extends SceneTree

const BossSkillCardHudSpec := preload("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
const Stage1DaljiBossSkillHudRenderer := preload("res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd")
const Stage2BossSkillHudRenderer := preload("res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd")
const Stage3BossSkillHudRenderer := preload("res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd")
const Stage4PonkBossSkillHudRenderer := preload("res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd")
const Stage5HongryunBossSkillHudRenderer := preload("res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd")
const Stage5HongryunState := preload("res://scripts/stages/stage5/stage5_hongryun_state.gd")
const Stage6TetriserBossSkillHudRenderer := preload("res://scripts/stages/stage6/stage6_tetriser_boss_skill_hud_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const Fb24Rev2 := preload("res://tests/support/fb24_d_rev2_contract.gd")

var _failures: Array[String] = []


func _init() -> void:
	Fb24Rev2.run(_expect)
	_verify_official_dalji_spec()
	_verify_commando_panel_avoidance_contract()
	_verify_stage_renderers_share_spec()
	_verify_stage_renderers_use_commando_avoidance()
	_verify_stage6_layout_avoids_commando_panel()
	_verify_stage_renderers_have_hover_tooltips()
	_verify_tooltip_avoids_owned_perk_strip()
	_verify_tooltip_description_capacity()
	_verify_stage_renderers_sort_by_next_activation()
	_verify_stage1_layout_uses_spec()
	_verify_stage1_layout_sorts_by_next_activation()
	_verify_common_next_activation_sort()
	_verify_stage5_layout_and_inferno_contract()
	_verify_japanese_status_labels()
	_verify_spanish_status_labels()
	_verify_portuguese_brazil_status_labels()
	_verify_russian_status_labels()

	if _failures.is_empty():
		print("boss_skill_card_hud_spec_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _verify_official_dalji_spec() -> void:
	_expect(is_equal_approx(BossSkillCardHudSpec.BASE_PILLAR_WIDTH, 80.0), "boss skillcard spec should keep the Dalji base pillar width")
	# 2026-07-21 카드 전체 확대 설계값: 38x12 베이스(3.17:1 — 카드 아트
	# 평균 종횡비 ~3.0:1 근접). 구 33.6x9은 폐기된 설계값.
	_expect(is_equal_approx(BossSkillCardHudSpec.CARD_WIDTH_BASE, 38.0), "boss skillcard spec should keep the enlarged card width base (38)")
	_expect(is_equal_approx(BossSkillCardHudSpec.CARD_HEIGHT_BASE, 12.0), "boss skillcard spec should keep the enlarged card height base (12)")
	_expect(BossSkillCardHudSpec.CARD_MIN_SIZE == Vector2(24.0, 10.0), "boss skillcard spec should keep Dalji minimum card size")
	var metrics: Dictionary = BossSkillCardHudSpec.get_card_metrics(80.0)
	_expect(_vector2_equal(_get_vector2(metrics.get("card_size", Vector2.ZERO)), Vector2(38.0, 12.0)), "official base pillar card rect should resolve to 38x12 after rounding and min clamp")


func _verify_commando_panel_avoidance_contract() -> void:
	var metrics: Dictionary = BossSkillCardHudSpec.get_card_metrics(260.0)
	var card_size: Vector2 = _get_vector2(metrics.get("card_size", Vector2.ZERO))
	var card_gap: float = float(metrics.get("card_gap", 0.0))
	var margin_x: float = float(metrics.get("margin_x", 0.0))
	var margin_y: float = float(metrics.get("margin_y", 0.0))
	var scale_factor: float = float(metrics.get("scale_factor", 1.0))
	var total_h: float = 3.0 * (card_size.y + card_gap) - card_gap
	var card_x: float = 260.0 - card_size.x - margin_x
	var game_offset := Vector2(260.0, 25.0)
	var centered_y: float = BossSkillCardHudSpec.resolve_stack_start_y(
		game_offset,
		750.0,
		total_h,
		margin_y,
		card_x,
		card_size.x,
		scale_factor
	)
	var panel_rect := Rect2(Vector2(card_x + 8.0, centered_y + total_h - 6.0), Vector2(card_size.x, 110.0))
	var shifted_y: float = BossSkillCardHudSpec.resolve_stack_start_y(
		game_offset,
		750.0,
		total_h,
		margin_y,
		card_x,
		card_size.x,
		scale_factor,
		panel_rect
	)
	var required_gap: float = BossSkillCardHudSpec.get_commando_firearm_panel_gap(scale_factor)
	_expect(shifted_y + total_h <= panel_rect.position.y - required_gap + 0.01, "boss skillcard shared layout should clear the Commando firearm panel")
	_expect(shifted_y < centered_y, "boss skillcard shared layout should move upward when the firearm panel overlaps its lane")


func _verify_stage_renderers_share_spec() -> void:
	var expected: Dictionary = BossSkillCardHudSpec.get_card_metrics(260.0)
	var renderers := [
		Stage1DaljiBossSkillHudRenderer.new(),
		Stage2BossSkillHudRenderer.new(),
		Stage3BossSkillHudRenderer.new(),
		Stage4PonkBossSkillHudRenderer.new(),
		Stage5HongryunBossSkillHudRenderer.new(),
	]
	for renderer in renderers:
		_expect(renderer.has_method("get_debug_card_metrics"), "boss skillcard renderer should expose debug card metrics")
		var metrics: Dictionary = renderer.get_debug_card_metrics(260.0)
		_expect(_metrics_equal(metrics, expected), "boss skillcard renderer should use the shared Dalji card metrics")


func _verify_stage_renderers_use_commando_avoidance() -> void:
	var renderer_paths := [
		"res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage1/stage1_gaksital_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage6/stage6_tetriser_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage7/stage7_akamu_boss_skill_hud_renderer.gd",
	]
	for path in renderer_paths:
		var source := FileAccess.get_file_as_string(path)
		_expect(source.find("commando_firearm_panel_rect") >= 0, "%s should read the Commando firearm panel rect" % path)
		if not path.contains("/stage2/"):
			_expect(source.contains("context.get(\"boss_skill_card_avoid_rect\", context.get(\"commando_firearm_panel_rect\", Rect2()))"), "%s must prefer the merged orb/firearm bounds" % path)
		var shared_layout := "BossSkillCardHudSpec.resolve_stack_start_y" if path.contains("/stage2/") else "BossSkillCardHudSpec.resolve_tray_stack_start_y"
		_expect(source.find(shared_layout) >= 0, "%s should use the shared avoidant stack layout" % path)
	var scene_drawer_source := FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
	_expect(scene_drawer_source.find("build_commando_firearm_panel_state_for_boss_hud") >= 0, "Stage 1 pillar HUD scene drawer should expose the firearm panel rect builder")
	_expect(scene_drawer_source.find("context[\"commando_firearm_panel_rect\"]") >= 0, "post-active HUD pass should seed the firearm panel rect into the draw context")
	var stage3_source := FileAccess.get_file_as_string("res://scripts/stages/stage3/stage3_pillar_scene_drawer.gd")
	_expect(stage3_source.contains("hud_context[\"boss_skill_card_avoid_rect\"]") and stage3_source.contains("hud_context[\"boss_skill_card_top_limit\"]"), "Stage 3 fresh HUD context must forward both layout bounds")


func _verify_stage6_layout_avoids_commando_panel() -> void:
	# Stage 6 Tetriser (4 boss skills + hatched lingpet = 5 cards) is the stage most
	# likely to overlap the Commando firearm HUD. Prove its rail actually shifts the
	# stack up above the firearm panel, not just that the source mentions the key.
	var renderer := Stage6TetriserBossSkillHudRenderer.new()
	var context := {
		"current_stage": 6,
		"stage6_boss_skill_hud_active": true,
		"view_size": Vector2(2048.0, 1152.0),
		"game_offset": Vector2(512.0, 64.0),
		"game_size": Vector2(1024.0, 1024.0),
		"stage6_boss_skill_hud_skills": [
			{"id": "stage6_tetro_drop", "progress": 0.10},
			{"id": "stage6_guard", "progress": 0.30},
			{"id": "stage6_wall", "progress": 0.55},
			{"id": "stage6_super", "progress": 0.75},
			{"id": "lingpet_skill", "progress": 0.90},
		],
	}
	var default_layout: Dictionary = renderer.build_card_layout(context)
	var default_top: float = _stack_top(default_layout)
	var default_bottom: float = _stack_bottom(default_layout)
	# Anchor an overlapping firearm panel just below the centered stack so the
	# default (no-avoid) layout demonstrably collides — this is the reported bug.
	var panel_rect := Rect2(Vector2(_stack_left(default_layout) + 6.0, default_bottom - 12.0), Vector2(60.0, 140.0))
	_expect(default_bottom > panel_rect.position.y, "default Stage 6 Tetriser cards should reproduce the Commando overlap risk")

	context["commando_firearm_panel_rect"] = panel_rect
	var shifted_layout: Dictionary = renderer.build_card_layout(context)
	var shifted_bottom: float = _stack_bottom(shifted_layout)
	var shifted_top: float = _stack_top(shifted_layout)
	var scale_factor: float = float(shifted_layout.get("scale_factor", 1.0))
	var required_gap: float = BossSkillCardHudSpec.get_commando_firearm_panel_gap(scale_factor)
	_expect(shifted_bottom <= panel_rect.position.y - required_gap + 0.01, "Commando-safe Stage 6 cards should sit above the firearm panel")
	_expect(shifted_top < default_top, "Commando-safe Stage 6 card stack should move upward instead of staying centered")

	context["commando_firearm_panel_rect"] = Rect2(Vector2(12.0, panel_rect.position.y), panel_rect.size)
	var far_layout: Dictionary = renderer.build_card_layout(context)
	_expect(is_equal_approx(_stack_top(far_layout), default_top), "unrelated left-edge panels should not move the Stage 6 card stack")


func _stack_top(layout: Dictionary) -> float:
	var rects: Array = layout.get("rects", [])
	if rects.is_empty():
		return 0.0
	return _get_rect(rects[0]).position.y


func _stack_bottom(layout: Dictionary) -> float:
	var rects: Array = layout.get("rects", [])
	if rects.is_empty():
		return 0.0
	return _get_rect(rects[rects.size() - 1]).end.y


func _stack_left(layout: Dictionary) -> float:
	var rects: Array = layout.get("rects", [])
	if rects.is_empty():
		return 0.0
	return _get_rect(rects[0]).position.x


func _get_rect(value: Variant) -> Rect2:
	if value is Rect2:
		return value
	return Rect2()


func _verify_stage_renderers_have_hover_tooltips() -> void:
	var common_source := FileAccess.get_file_as_string("res://scripts/stages/common/boss_skill_card_hud_spec.gd")
	_expect(common_source.find("draw_skill_tooltip") >= 0, "boss skillcard shared spec should expose tooltip drawing")
	var renderer_paths := [
		"res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd",
	]
	for path in renderer_paths:
		var source := FileAccess.get_file_as_string(path)
		_expect(source.find("get_mouse_position") >= 0, "%s should read the mouse position for skillcard hover" % path)
		_expect(source.find("draw_skill_tooltip") >= 0, "%s should draw a skillcard tooltip on hover" % path)
		_expect(source.find("_get_tooltip_info") >= 0, "%s should provide localized skillcard tooltip copy" % path)
	var stage5_source := FileAccess.get_file_as_string("res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd")
	var stage5_pillar_source := FileAccess.get_file_as_string("res://scripts/stages/stage5/stage5_hongryun_pillar_scene_drawer.gd")
	var stage5_legacy_pillar_source := FileAccess.get_file_as_string("res://scripts/stages/stage5/stage5_pillar_scene_drawer.gd")
	_expect(stage5_source.find("\"hongryun_fire_machine\"") < 0, "Stage 5 fire machine should not be a Hongryun boss skill card")
	_expect(stage5_pillar_source.find("_append_fire_machine_hud_skill") < 0, "Stage 5 Hongryun pillar drawer should not append the fire machine to boss skill cards")
	_expect(stage5_legacy_pillar_source.find("_append_fire_machine_hud_skill") < 0, "Stage 5 legacy pillar drawer should not append the fire machine to boss skill cards")


# 2026-09-13 사용자 지적: 보스 스킬카드 툴팁이 좌측 보유 무공 스트립(카드 HUD 뒤
# 패스에서 그려짐)에 가려졌다. 툴팁은 스트립 사각을 받아 스트립과 카드 사이로
# 들어가고, 틈이 좁으면 스트립 세로 범위 밖으로, 그래도 안 되면 카드 오른쪽으로.
func _verify_tooltip_avoids_owned_perk_strip() -> void:
	var view_size := Vector2(1920.0, 1080.0)
	var pillar_w := 580.0
	var scale := 1.0
	var gap: float = maxf(4.0, round(BossSkillCardHudSpec.TOOLTIP_GAP_BASE * scale))
	var width: float = BossSkillCardHudSpec.TOOLTIP_WIDTH_BASE * scale
	var height := 90.0
	# 스트립: 좌측 letterbox 세로 한 줄(x 6..58, y 60..540). 카드는 필러 오른쪽 가장자리.
	var strip := Rect2(6.0, 60.0, 52.0, 480.0)
	var card := Rect2(pillar_w - 60.0, 300.0, 40.0, 12.0)

	# 기본 자리(카드 왼쪽·세로 중앙)가 스트립과 안 겹치면 경계는 6 그대로 = 기존 배치.
	var far_card := Rect2(pillar_w - 60.0, 800.0, 40.0, 12.0)
	_expect(is_equal_approx(BossSkillCardHudSpec.resolve_tooltip_left_bound(far_card, view_size, width, height, gap, strip), BossSkillCardHudSpec.TOOLTIP_EDGE_MARGIN), "tooltip left bound should stay at the edge margin when the default slot does not overlap the strip")
	var far_pos: Vector2 = BossSkillCardHudSpec.resolve_tooltip_position(far_card, view_size, pillar_w, width, height, gap, BossSkillCardHudSpec.TOOLTIP_EDGE_MARGIN, strip)
	_expect(is_equal_approx(far_pos.x, far_card.position.x - width - gap), "non-overlapping tooltip should keep the legacy left-of-card slot")
	# 빈 회피 사각 = 옛 동작과 동일(회귀 방지).
	_expect(is_equal_approx(BossSkillCardHudSpec.resolve_tooltip_left_bound(card, view_size, width, height, gap, Rect2()), BossSkillCardHudSpec.TOOLTIP_EDGE_MARGIN), "empty avoid rect should not move the tooltip left bound")

	# 넓은 필러: 기본 자리 x = 520-168-8 = 344 → 스트립(끝 58)과 안 겹친다. 기존 자리 유지.
	_expect(not Rect2(card.position.x - width - gap, 261.0, width, height).intersects(strip), "fixture sanity: wide pillar default slot is clear of the strip")

	# 좁은 필러(카드가 스트립 바로 옆): 기본 자리가 스트립을 덮는다 → 경계가 스트립 오른쪽으로.
	var narrow_pillar := 240.0
	var narrow_card := Rect2(narrow_pillar - 50.0, 300.0, 40.0, 12.0)
	var default_rect := Rect2(narrow_card.position.x - width - gap, 261.0, width, height)
	_expect(default_rect.intersects(strip), "fixture sanity: narrow pillar default slot overlaps the strip")
	var bound: float = BossSkillCardHudSpec.resolve_tooltip_left_bound(narrow_card, view_size, width, height, gap, strip)
	_expect(is_equal_approx(bound, strip.end.x + gap), "overlapping tooltip should push its left bound to the strip's right edge + gap")
	# 스트립~카드 틈 = 190-8-66 = 116 < 최소폭 120 → 폭 유지·세로 회피(스트립 아래).
	var narrow_width: float = BossSkillCardHudSpec.resolve_tooltip_width(narrow_card, scale, gap, bound)
	_expect(is_equal_approx(narrow_width, width), "gap narrower than the minimum width should keep the full tooltip width")
	var narrow_pos: Vector2 = BossSkillCardHudSpec.resolve_tooltip_position(narrow_card, view_size, narrow_pillar, narrow_width, height, gap, bound, strip)
	var narrow_rect := Rect2(narrow_pos, Vector2(narrow_width, height))
	_expect(not narrow_rect.intersects(strip), "resolved tooltip must not intersect the owned perk strip")
	_expect(is_equal_approx(narrow_pos.y, strip.end.y + gap), "narrow gap should dodge below the strip at full width")
	_expect(narrow_rect.end.x <= narrow_pillar, "vertical dodge should stay on the pillar side, not over the playfield")

	# 중간 필러: 틈이 최소폭 이상이면 폭을 줄여 스트립과 카드 사이로 들어간다.
	var mid_pillar := 260.0
	var mid_card := Rect2(mid_pillar - 50.0, 300.0, 40.0, 12.0)
	var mid_bound: float = BossSkillCardHudSpec.resolve_tooltip_left_bound(mid_card, view_size, width, height, gap, strip)
	_expect(is_equal_approx(mid_bound, strip.end.x + gap), "mid pillar default slot overlaps the strip and should be pushed")
	var mid_width: float = BossSkillCardHudSpec.resolve_tooltip_width(mid_card, scale, gap, mid_bound)
	_expect(mid_width < width and mid_width >= BossSkillCardHudSpec.TOOLTIP_MIN_LEFT_WIDTH, "mid pillar should shrink the tooltip into the strip-card gap")
	var mid_pos: Vector2 = BossSkillCardHudSpec.resolve_tooltip_position(mid_card, view_size, mid_pillar, mid_width, height, gap, mid_bound, strip)
	var mid_rect := Rect2(mid_pos, Vector2(mid_width, height))
	_expect(not mid_rect.intersects(strip), "shrunk tooltip must clear the strip")
	_expect(is_equal_approx(mid_pos.x, mid_card.position.x - mid_width - gap), "shrunk tooltip should sit directly left of the card")
	_expect(is_equal_approx(mid_pos.y, 261.0), "shrunk tooltip keeps the card-centred vertical slot")

	# 세로 회피도 불가(스트립이 화면 세로를 다 차지)하면 카드 오른쪽 폴백.
	var tall_strip := Rect2(6.0, 6.0, 52.0, view_size.y - 12.0)
	var tall_bound: float = BossSkillCardHudSpec.resolve_tooltip_left_bound(narrow_card, view_size, width, height, gap, tall_strip)
	var tall_pos: Vector2 = BossSkillCardHudSpec.resolve_tooltip_position(narrow_card, view_size, narrow_pillar, width, height, gap, tall_bound, tall_strip)
	_expect(is_equal_approx(tall_pos.x, narrow_card.end.x + gap), "no vertical room should fall back to the right of the card")

	# 통합 레이아웃 정책: 축소해도 설명이 안 잘리면 축소, 잘리면 폭 유지 + 세로 회피,
	# 세로 자리도 없으면 잘리는 축소. 줄바꿈은 "폭 - 20 패딩당 글자 수" 스텁으로 결정적.
	var text_px := 260.0  # 168 폭(텍스트 148)에 2줄, 136 폭(텍스트 116)엔 3줄 필요
	var wrap_stub := func(wrap_width: float, max_lines: int) -> Array[String]:
		var needed: int = int(ceil(text_px / maxf(1.0, wrap_width - 20.0)))
		var lines: Array[String] = []
		for i in range(mini(needed, max_lines)):
			lines.append("line%d" % i)
		return lines
	var short_stub := func(wrap_width: float, max_lines: int) -> Array[String]:
		var lines: Array[String] = []
		for i in range(mini(1, max_lines)):
			lines.append("short")
		return lines
	var fixed_h := 57.0
	var line_adv := 18.0
	var min_h := 58.0
	# (a) 짧은 설명: 축소해도 안 잘림 → 스트립~카드 틈으로 축소.
	var short_layout: Dictionary = BossSkillCardHudSpec.resolve_tooltip_layout(mid_card, view_size, mid_pillar, scale, gap, strip, short_stub, 2, fixed_h, line_adv, min_h)
	_expect(float(short_layout.get("width", 0.0)) < width, "short description should accept the strip-card shrink")
	_expect(is_equal_approx((short_layout.get("pos", Vector2.ZERO) as Vector2).x, mid_card.position.x - float(short_layout.get("width", 0.0)) - gap), "shrunk short tooltip sits left of the card")
	_expect(not Rect2(short_layout.get("pos", Vector2.ZERO), Vector2(float(short_layout.get("width", 0.0)), float(short_layout.get("height", 0.0)))).intersects(strip), "shrunk short tooltip clears the strip")
	# (b) 긴 설명: 축소하면 3줄 > 2줄 캡 → 폭 유지, 스트립 아래로 세로 회피(잘림 없음).
	var long_layout: Dictionary = BossSkillCardHudSpec.resolve_tooltip_layout(mid_card, view_size, mid_pillar, scale, gap, strip, wrap_stub, 2, fixed_h, line_adv, min_h)
	_expect(is_equal_approx(float(long_layout.get("width", 0.0)), width), "truncating shrink should be refused when a vertical dodge exists (full width kept)")
	_expect((long_layout.get("desc_lines", []) as Array).size() == 2, "full-width long description keeps both lines")
	var long_pos: Vector2 = long_layout.get("pos", Vector2.ZERO)
	_expect(is_equal_approx(long_pos.y, strip.end.y + gap), "long description dodges below the strip instead of truncating")
	_expect(not Rect2(long_pos, Vector2(float(long_layout.get("width", 0.0)), float(long_layout.get("height", 0.0)))).intersects(strip), "dodged long tooltip clears the strip")
	# (c) 긴 설명 + 세로 자리 없음(스트립이 화면 세로 전부): 잘리는 축소를 받아들인다.
	var cramped_layout: Dictionary = BossSkillCardHudSpec.resolve_tooltip_layout(mid_card, view_size, mid_pillar, scale, gap, tall_strip, wrap_stub, 2, fixed_h, line_adv, min_h)
	_expect(float(cramped_layout.get("width", 0.0)) < width, "no vertical room: accept the truncating shrink as the last pillar-side option")
	_expect(not Rect2(cramped_layout.get("pos", Vector2.ZERO), Vector2(float(cramped_layout.get("width", 0.0)), float(cramped_layout.get("height", 0.0)))).intersects(tall_strip), "cramped shrunk tooltip still clears the strip")
	# (d) 겹침 없음: 옛 배치 그대로(폭·자리 불변).
	var clear_layout: Dictionary = BossSkillCardHudSpec.resolve_tooltip_layout(far_card, view_size, pillar_w, scale, gap, strip, wrap_stub, 2, fixed_h, line_adv, min_h)
	_expect(is_equal_approx(float(clear_layout.get("width", 0.0)), width) and is_equal_approx((clear_layout.get("pos", Vector2.ZERO) as Vector2).x, far_card.position.x - width - gap), "non-overlapping layout keeps the legacy slot and width")

	# 배선: 공용 스펙 호출자 전부와 인라인 복사본(달지·홍련)이 스트립 사각을 넘긴다.
	var caller_paths := [
		"res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage1/stage1_gaksital_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage1/stage1_pododaejang_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage6/stage6_tetriser_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage7/stage7_akamu_boss_skill_hud_renderer.gd",
	]
	for path in caller_paths:
		var source := FileAccess.get_file_as_string(path)
		_expect(source.find("BossSkillCardHudSpec.get_owned_strip_rect(context)") >= 0, "%s should hand the owned perk strip rect to its skillcard tooltip" % path)
	for inline_path in ["res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd", "res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd"]:
		var inline_source := FileAccess.get_file_as_string(inline_path)
		_expect(inline_source.find("BossSkillCardHudSpec.resolve_tooltip_layout(") >= 0, "%s inline tooltip should lay itself out through the shared strip-aware resolver" % inline_path)
	# 스테이지 2·3 필러 드로어는 hud_context 를 새로 만들므로 스트립 사각을 전달해야 한다.
	for drawer_path in ["res://scripts/stages/stage2/stage2_pillar_scene_drawer.gd", "res://scripts/stages/stage3/stage3_pillar_scene_drawer.gd"]:
		var drawer_source := FileAccess.get_file_as_string(drawer_path)
		_expect(drawer_source.find("hud_context[\"boss_skill_card_owned_strip_rect\"]") >= 0, "%s should forward the owned perk strip rect into the boss skill hud context" % drawer_path)
	# 발행자: 보스 HUD 앞에서 스트립 사각을 context 에 싣는 stage1 필러 HUD 드로어.
	var publisher_source := FileAccess.get_file_as_string("res://scripts/stages/stage1/stage1_pillar_hud_scene_drawer.gd")
	_expect(publisher_source.find("context[\"boss_skill_card_owned_strip_rect\"] = strip") >= 0, "stage1 pillar hud drawer should publish the owned perk strip rect before the boss skill hud draws")


func _verify_tooltip_description_capacity() -> void:
	_expect(BossSkillCardHudSpec.TOOLTIP_MAX_DESC_LINES >= 6, "shared boss tooltips should retain the six lines required by current boss descriptions")
	_expect(Stage1DaljiBossSkillHudRenderer.TOOLTIP_MAX_DESC_LINES == BossSkillCardHudSpec.TOOLTIP_MAX_DESC_LINES, "Stage 1 Dalji tooltips should inherit the shared description capacity")
	_expect(Stage5HongryunBossSkillHudRenderer.TOOLTIP_MAX_DESC_LINES == BossSkillCardHudSpec.TOOLTIP_MAX_DESC_LINES, "Stage 5 Hongryun tooltips should inherit the shared description capacity")
	var font: Font = ThemeDB.fallback_font
	var max_text_width := 148.0
	var longest_common_description := "0.5초 시전 후 일반 상태에서는 2체, 초각성 상태에서는 4체의 분신을 전개합니다. 분신은 10초 동안 이동하며 공을 받으면 대신 반사하고 사라집니다."
	var common_lines: Array[String] = BossSkillCardHudSpec._wrap_text(
		longest_common_description,
		font,
		11,
		max_text_width,
		BossSkillCardHudSpec.TOOLTIP_MAX_DESC_LINES
	)
	_expect(_joined_without_spaces(common_lines) == longest_common_description.replace(" ", ""), "shared tooltip wrapping should preserve the complete longest Stage 7 description")
	var water_cannon_description: String = str(Stage2BossSkillHudRenderer.new()._get_tooltip_info("water_cannon").get("description", ""))
	_expect(water_cannon_description.contains("4점") and water_cannon_description.contains("격노"), "Stage 2 water-cannon tooltip should explain both runtime unlock paths")
	var water_cannon_lines: Array[String] = BossSkillCardHudSpec._wrap_text(
		water_cannon_description,
		font,
		11,
		max_text_width,
		BossSkillCardHudSpec.TOOLTIP_MAX_DESC_LINES
	)
	_expect(_joined_without_spaces(water_cannon_lines) == water_cannon_description.replace(" ", ""), "Stage 2 water-cannon tooltip should retain its complete unlock explanation")

	var dalji_renderer := Stage1DaljiBossSkillHudRenderer.new()
	var dalji_description: String = str(dalji_renderer._get_tooltip_info("whip").get("description", ""))
	var dalji_lines: Array[String] = dalji_renderer._wrap_text(dalji_description, font, 11, max_text_width, Stage1DaljiBossSkillHudRenderer.TOOLTIP_MAX_DESC_LINES)
	_expect(_joined_without_spaces(dalji_lines) == dalji_description.replace(" ", ""), "Stage 1 Dalji tooltip wrapping should preserve its complete description")

	var hongryun_renderer := Stage5HongryunBossSkillHudRenderer.new()
	var hongryun_description: String = str(hongryun_renderer._get_tooltip_info("hongryun_inferno").get("description", ""))
	var hongryun_lines: Array[String] = hongryun_renderer._wrap_text(hongryun_description, font, 11, max_text_width, Stage5HongryunBossSkillHudRenderer.TOOLTIP_MAX_DESC_LINES)
	_expect(_joined_without_spaces(hongryun_lines) == hongryun_description.replace(" ", ""), "Stage 5 Hongryun tooltip wrapping should preserve its complete description")


func _verify_stage_renderers_sort_by_next_activation() -> void:
	var renderer_paths := [
		"res://scripts/stages/stage1/stage1_dalji_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage2/stage2_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage3/stage3_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage4/stage4_ponk_boss_skill_hud_renderer.gd",
		"res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd",
	]
	for path in renderer_paths:
		var source := FileAccess.get_file_as_string(path)
		_expect(source.find("compare_skill_entries_by_next_activation") >= 0, "%s should sort the rail by next scheduled activation" % path)


func _verify_stage1_layout_uses_spec() -> void:
	var renderer := Stage1DaljiBossSkillHudRenderer.new()
	var context := {
		"current_stage": 1,
		"stage1_dalji_boss_skill_hud_active": true,
		"view_size": Vector2(1280.0, 800.0),
		"game_offset": Vector2(260.0, 25.0),
		"game_size": Vector2(760.0, 750.0),
		"stage1_dalji_boss_skill_hud_skills": [
			{"id": "whip", "progress": 0.10},
			{"id": "spinning_top", "progress": 0.35},
		],
	}
	var layout: Dictionary = renderer.build_card_layout(context)
	var rects: Array = layout.get("rects", [])
	_expect(rects.size() == 2, "Stage 1 Dalji layout should build two card rects")
	if rects.size() < 1:
		return
	var expected_size: Vector2 = _get_vector2(BossSkillCardHudSpec.get_card_metrics(260.0).get("card_size", Vector2.ZERO))
	var first_rect: Rect2 = rects[0]
	_expect(_vector2_equal(first_rect.size, expected_size), "Stage 1 Dalji layout rect should use the shared official card size")


func _verify_stage1_layout_sorts_by_next_activation() -> void:
	var renderer := Stage1DaljiBossSkillHudRenderer.new()
	var context := {
		"current_stage": 1,
		"stage1_dalji_boss_skill_hud_active": true,
		"view_size": Vector2(1280.0, 800.0),
		"game_offset": Vector2(260.0, 25.0),
		"game_size": Vector2(760.0, 750.0),
		"stage1_dalji_boss_skill_hud_skills": [
			{"id": "later", "status": "charging", "sort_remaining": 6.0, "progress": 0.90},
			{"id": "locked", "status": "locked", "sort_remaining": 0.1, "progress": 0.99},
			{"id": "soon", "status": "charging", "sort_remaining": 1.0, "progress": 0.10},
		],
	}
	var layout: Dictionary = renderer.build_card_layout(context)
	var entries: Array = layout.get("entries", [])
	_expect(entries.size() == 3, "Stage 1 Dalji layout should keep all sortable skill entries")
	_expect(_entry_ids(entries) == ["soon", "later", "locked"], "Stage 1 Dalji layout should put the next scheduled skill at the top")


func _verify_common_next_activation_sort() -> void:
	var entries := [
		{"id": "locked", "status": "locked", "cooldown_remaining": 0.1, "cooldown_total": 10.0, "progress": 0.99},
		{"id": "later", "status": "charging", "cooldown_remaining": 8.0, "cooldown_total": 10.0, "progress": 0.20},
		{"id": "casting", "status": "casting", "cooldown_remaining": 40.0, "cooldown_total": 40.0, "progress": 1.0},
		{"id": "soon", "status": "charging", "cooldown_remaining": 2.0, "cooldown_total": 40.0, "progress": 0.95},
		{"id": "ready", "status": "ready", "ready": true, "cooldown_remaining": 0.0, "cooldown_total": 25.0, "progress": 1.0},
	]
	entries.sort_custom(Callable(self, "_sort_by_next_activation"))
	_expect(_entry_ids(entries) == ["casting", "ready", "soon", "later", "locked"], "shared boss skillcard sort should use next activation time, with locked/used last")


func _verify_stage5_layout_and_inferno_contract() -> void:
	var state := Stage5HongryunState.new()
	state.debug_set_dragon_orb_count(4)
	var context: Dictionary = state.get_hud_context()
	var skills: Array = context.get("stage5_boss_skill_hud_skills", [])
	_expect(skills.size() == 2, "Stage 5 Hongryun HUD context should ship only the two Hongryun boss skill cards")
	var inferno: Dictionary = _find_skill(skills, "hongryun_inferno")
	_expect(str(inferno.get("render_kind", "")) == "dragon_orb_gauge", "Stage 5 inferno card should expose the dragon-orb render kind")
	_expect(str(inferno.get("status", "")) == "charging", "Stage 5 inferno card should charge before 5 dragon orbs")

	state.debug_force_inferno_ready()
	state.register_boss_paddle_contact(Vector2(20.0, -30.0), {})
	context = state.get_hud_context()
	skills = context.get("stage5_boss_skill_hud_skills", [])
	inferno = _find_skill(skills, "hongryun_inferno")
	_expect(str(inferno.get("status", "")) == "inferno_charge", "Stage 5 inferno charge phase should expose its own HUD status")
	_expect(is_equal_approx(float(inferno.get("inferno_charge_progress", 0.0)), 1.0), "Stage 5 inferno charge should begin with a full wedge progress")
	_expect(state.should_skip_ball_motion_step(), "Stage 5 inferno charge should request the ball motion hijack")

	var renderer := Stage5HongryunBossSkillHudRenderer.new()
	renderer.prewarm_assets()
	var asset_status: Dictionary = renderer.get_asset_status()
	_expect(bool(asset_status.get("orb_fill_sheet_texture", false)), "Stage 5 inferno card should load the AutoSprite orb fill sheet")
	var layout_context := context.duplicate(true)
	layout_context["current_stage"] = 5
	layout_context["view_size"] = Vector2(1280.0, 800.0)
	layout_context["game_offset"] = Vector2(260.0, 25.0)
	layout_context["game_size"] = Vector2(760.0, 750.0)
	var layout: Dictionary = renderer.build_card_layout(layout_context)
	var rects: Array = layout.get("rects", [])
	_expect(rects.size() == 2, "Stage 5 Hongryun renderer should build two card rects from state context")
	if rects.size() > 0:
		var expected_size: Vector2 = _get_vector2(BossSkillCardHudSpec.get_card_metrics(260.0).get("card_size", Vector2.ZERO))
		var first_rect: Rect2 = rects[0]
		_expect(_vector2_equal(first_rect.size, expected_size), "Stage 5 Hongryun layout rect should use the shared official card size")


func _verify_japanese_status_labels() -> void:
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_JAPANESE)
	_expect(BossSkillCardHudSpec._format_cooldown_label(3.0) == "クールタイム3秒", "boss skillcard cooldown labels should localize to Japanese")
	_expect(BossSkillCardHudSpec._format_seconds(3.5) == "3.5秒", "boss skillcard seconds should localize to Japanese")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _verify_spanish_status_labels() -> void:
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_SPANISH)
	_expect(BossSkillCardHudSpec._format_cooldown_label(3.0) == "Recarga 3s", "boss skillcard cooldown labels should localize to Spanish")
	_expect(BossSkillCardHudSpec._format_seconds(3.5) == "3.5s", "boss skillcard seconds should localize to Spanish")
	_expect(BossSkillCardHudSpec._get_tooltip_status_text({"progress": 0.42}, {}) == "Carga 42%", "boss skillcard charge text should localize to Spanish")
	_expect(Stage1DaljiBossSkillHudRenderer.new()._get_tooltip_status_text({"progress": 0.5}) == "Carga 50%", "Stage 1 boss skillcard charge text should localize to Spanish")
	_expect(Stage5HongryunBossSkillHudRenderer.new()._get_tooltip_status_text({"progress": 0.5}) == "Carga 50%", "Stage 5 boss skillcard charge text should localize to Spanish")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _verify_portuguese_brazil_status_labels() -> void:
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_PORTUGUESE_BRAZIL)
	_expect(BossSkillCardHudSpec._format_cooldown_label(3.0) == "Recarga 3s", "boss skillcard cooldown labels should localize to Brazilian Portuguese")
	_expect(BossSkillCardHudSpec._format_seconds(3.5) == "3.5s", "boss skillcard seconds should localize to Brazilian Portuguese")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _verify_russian_status_labels() -> void:
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_RUSSIAN)
	_expect(BossSkillCardHudSpec._format_cooldown_label(3.0) == "Перезарядка 3с", "boss skillcard cooldown labels should localize to Russian")
	_expect(BossSkillCardHudSpec._format_seconds(3.5) == "3.5с", "boss skillcard seconds should localize to Russian")
	LanguageSettings.set_language(LanguageSettings.LANGUAGE_KOREAN)


func _metrics_equal(left: Dictionary, right: Dictionary) -> bool:
	return (
		is_equal_approx(float(left.get("scale_factor", 0.0)), float(right.get("scale_factor", 0.0)))
		and _vector2_equal(_get_vector2(left.get("card_size", Vector2.ZERO)), _get_vector2(right.get("card_size", Vector2.ZERO)))
		and is_equal_approx(float(left.get("card_gap", 0.0)), float(right.get("card_gap", 0.0)))
		and is_equal_approx(float(left.get("margin_x", 0.0)), float(right.get("margin_x", 0.0)))
		and is_equal_approx(float(left.get("margin_y", 0.0)), float(right.get("margin_y", 0.0)))
	)


func _vector2_equal(left: Vector2, right: Vector2) -> bool:
	return is_equal_approx(left.x, right.x) and is_equal_approx(left.y, right.y)


func _get_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	return Vector2.ZERO


func _find_skill(skills: Array, skill_id: String) -> Dictionary:
	for value in skills:
		if value is Dictionary and str((value as Dictionary).get("id", "")) == skill_id:
			return value
	return {}


func _entry_ids(entries: Array) -> Array[String]:
	var ids: Array[String] = []
	for entry in entries:
		if entry is Dictionary:
			ids.append(str((entry as Dictionary).get("id", "")))
	return ids


func _joined_without_spaces(lines: Array[String]) -> String:
	var joined := ""
	for line in lines:
		joined += line
	return joined.replace(" ", "")


func _sort_by_next_activation(a: Dictionary, b: Dictionary) -> bool:
	return BossSkillCardHudSpec.compare_skill_entries_by_next_activation(a, b)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
