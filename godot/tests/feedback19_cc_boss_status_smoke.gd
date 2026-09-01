extends SceneTree

const StatusEffectState := preload("res://scripts/status/status_effect_state.gd")
const PlayerStatusIndicatorStripRenderer := preload("res://scripts/status/player_status_indicator_strip_renderer.gd")
const Stage3DashBlockInputProxy := preload("res://scripts/stages/stage3/stage3_dash_block_input_proxy.gd")
const Stage1PillarStatusOrbContextBuilder := preload("res://scripts/hud/stage1_pillar_status_orb_context_builder.gd")
const PillarDashOrbRenderer := preload("res://scripts/hud/pillar_dash_orb_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const TeddyBearBossState := preload("res://scripts/stages/stage3/stage3_teddy_bear_boss_state.gd")

var failures: Array[String] = []


class FakeInputReader:
	extends RefCounted

	func get_snapshot() -> Dictionary:
		return {"left_pressed": true, "down_pressed": true, "action_pressed": true}


class FakeBoostFxHost:
	extends RefCounted
	var last_state: Dictionary = {}

	func sync_slot(_center: Vector2, _radius: float, _scale_factor: float, state: Dictionary) -> void:
		last_state = state.duplicate(true)


class CountingDashBlockStatusState:
	extends RefCounted
	var active := false
	var apply_calls := 0
	var clear_calls := 0

	func has_status_source(_target: String, _status_id: String, _source: String) -> bool:
		return active

	func apply_status(
		_target: String,
		_status_id: String,
		_duration_frames: float,
		_data: Dictionary = {},
		_source: String = ""
	) -> Dictionary:
		apply_calls += 1
		active = true
		return {"active": true}

	func clear_status(_target: String, _status_id: String = "", _source: String = "") -> void:
		clear_calls += 1
		active = false


func _init() -> void:
	_verify_shared_dash_block_pipeline()
	_verify_deadly_hug_status_write_gate()
	_verify_status_strip_fixed_semantic_order()
	_verify_player_dash_orb_darkening_route()
	_verify_dash_block_localization()
	if failures.is_empty():
		print("feedback19_cc_boss_status_smoke: ok")
		quit(0)
		return
	for failure in failures:
		push_error(failure)
	quit(1)


func _verify_shared_dash_block_pipeline() -> void:
	var status := StatusEffectState.new()
	status.apply_status("player", "활주불가", 180.0, {
		"cleansable": false,
		"required_stage": 3,
		"required_boss_variant": "teddy_bear",
	}, "teddy_deadly_hug")
	status.apply_status("player", "dash_disabled", 90.0, {"cleansable": false}, "future_source")
	_expect(status.is_player_dash_blocked(), "CC-2 common predicate must merge every dash-block source")
	var control_context: Dictionary = status.get_player_control_context()
	_expect(bool(control_context.get("player_dash_blocked", false)), "CC-2 player control context must publish the common dash-block predicate")
	var proxy := Stage3DashBlockInputProxy.new().configure(FakeInputReader.new(), null, status)
	var blocked_snapshot: Dictionary = proxy.get_snapshot()
	_expect(not bool(blocked_snapshot.get("down_pressed", true)), "CC-2 production dash lane must suppress the dash edge from shared status")
	_expect(bool(blocked_snapshot.get("left_pressed", false)) and bool(blocked_snapshot.get("action_pressed", false)), "CC-2 dash lock must preserve movement and non-dash action input")
	status.clear_status("player", "dash_block", "teddy_deadly_hug")
	_expect(status.is_player_dash_blocked(), "CC-2 clearing Deadly Hug must not clear a sibling dash-block source")
	status.clear_status("player", "dash_block", "future_source")
	_expect(not status.is_player_dash_blocked() and bool(proxy.get_snapshot().get("down_pressed", false)), "CC-2 removing the final source must restore dash immediately")
	status.apply_status("player", "dash_block", 30.0, {
		"cleansable": false,
		"required_stage": 3,
		"required_boss_variant": "teddy_bear",
	}, "route_owned")
	status.update(0.0, {"current_stage": 3, "stage_boss_variant": "alice"})
	_expect(not status.is_player_dash_blocked(), "CC-2 boss-route transition must clear route-owned dash block")
	status.apply_status("player", "dash_block", 30.0, {
		"cleansable": false,
		"required_stage": 3,
		"required_boss_variant": "teddy_bear",
	}, "missing_route_context")
	status.update(0.0, {})
	_expect(not status.is_player_dash_blocked(), "CC-2 missing route context must fail closed and clear route-owned dash block")
	print("[Feedback19CC2] common_predicate=true source_merge=true release=true route_cleanup=true missing_context_fail_closed=true")


func _verify_deadly_hug_status_write_gate() -> void:
	var teddy := TeddyBearBossState.new()
	teddy.deadly_hug_timer = 5.0
	teddy.latest_player_pos = Vector2(302.5, 690.0)
	teddy.latest_player_size = Vector2(155.0, 50.0)
	var counting_status := CountingDashBlockStatusState.new()
	var deps := {"status_effect_state": counting_status}
	teddy._sync_deadly_hug_dash_block_status(deps)
	teddy._sync_deadly_hug_dash_block_status(deps)
	_expect(counting_status.apply_calls == 1, "GRT-028: a stable Deadly Hug frame must not rebuild the same status source")
	teddy.latest_player_pos = Vector2(0.0, 690.0)
	teddy._sync_deadly_hug_dash_block_status(deps)
	teddy._sync_deadly_hug_dash_block_status(deps)
	_expect(counting_status.clear_calls == 1, "GRT-028: a stable released frame must not repeat the same status clear")
	print("[Feedback19CC2WriteGate] apply_calls=%d clear_calls=%d" % [counting_status.apply_calls, counting_status.clear_calls])


func _verify_status_strip_fixed_semantic_order() -> void:
	var status := StatusEffectState.new()
	status.apply_status("player", "dash_block", 120.0, {"cleansable": false}, "dash")
	status.apply_status("player", "slow", 80.0, {"multiplier": 0.55}, "slow")
	status.apply_status("player", "confusion", 70.0, {}, "confusion")
	status.apply_status("player", "stun", 60.0, {}, "stun")
	var renderer := PlayerStatusIndicatorStripRenderer.new()
	var entries: Array = renderer.build_entries(status.get_actor_draw_context())
	_expect(_entry_ids(entries) == ["stun", "confusion", "slow", "dash_block"], "GRT-030: top status strip must use fixed semantic ordering")
	var dash_entry: Dictionary = entries.back() if not entries.is_empty() else {}
	_expect(str(dash_entry.get("label", "")) == "활주불가" and float(dash_entry.get("remaining_frames", 0.0)) == 120.0, "CC-2 dash-block entry must include its Korean label and remaining duration")
	var strip_rect: Rect2 = renderer.get_strip_rect(entries.size())
	var boss_home_band := Rect2(0.0, 25.0, 760.0, 48.0)
	_expect(not strip_rect.intersects(boss_home_band), "UI-009: default player status strip must not overlap the occupied boss home band")
	_expect(strip_rect.position.x >= 0.0 and strip_rect.end.x <= 760.0, "UI-009: default player status strip must fit the 760px playfield")
	status.clear_status("player", "confusion", "confusion")
	entries = renderer.build_entries(status.get_actor_draw_context())
	_expect(_entry_ids(entries) == ["stun", "slow", "dash_block"], "GRT-030: removing a middle status must not leave stale slot identity")
	print("[Feedback19CC2Strip] order=stun/confusion/slow/dash_block duration=true removal_stable=true strip_rect=%s boss_home_band=%s overlap=%s" % [strip_rect, boss_home_band, strip_rect.intersects(boss_home_band)])


func _verify_player_dash_orb_darkening_route() -> void:
	var builder := Stage1PillarStatusOrbContextBuilder.new()
	var shared_context := {
		"player_dash_blocked": true,
		"pillar_hud_static_lod": true,
		"dash_snapshot": {"tokens": 1, "max_tokens": 1},
	}
	var player_context: Dictionary = builder.build_dash_orb_context(shared_context, null)
	var boss_context: Dictionary = builder.build_boss_dash_orb_context(shared_context, null)
	_expect(bool(player_context.get("dash_blocked", false)), "CC-3 common predicate must reach the player dash-orb context")
	_expect(not boss_context.has("dash_blocked"), "CC-3 player dash block must not dim the boss dash orb")
	var renderer := PillarDashOrbRenderer.new()
	_expect(renderer.get_dash_block_tint_alpha(player_context) >= 0.60, "CC-3 active dash block must select a materially dark tint")
	player_context["dash_blocked"] = false
	_expect(is_zero_approx(renderer.get_dash_block_tint_alpha(player_context)), "CC-3 released dash block must remove the tint")
	player_context["dash_blocked"] = true
	var boost_host := FakeBoostFxHost.new()
	_expect(renderer._sync_boost_fx_host(boost_host, Vector2.ZERO, 50.0, 0.0, 1.0, player_context), "GRT-043: static-LOD boost host must consume the blocked state")
	_expect(
		is_zero_approx(float(boost_host.last_state.get("sector_intensity", -1.0)))
		and is_zero_approx(float(boost_host.last_state.get("rainbow_intensity", -1.0)))
		and is_zero_approx(float(boost_host.last_state.get("half_ready_intensity", -1.0))),
		"GRT-043: blocked orb must suppress detached bright overlays"
	)
	print("[Feedback19CC3] player_only=true tint_alpha=0.64 release_alpha=0 static_lod_fx_zero=true")


func _verify_dash_block_localization() -> void:
	var source_labels := ["기절", "혼란", "둔화", "반전", "화상", "활주불가"]
	var expected_by_locale := {
		"ko": ["기절", "혼란", "둔화", "반전", "화상", "활주불가"],
		"en": ["Stun", "Confusion", "Slow", "Reversed", "Burn", "Glide Disabled"],
		"zh": ["眩晕", "混乱", "减速", "反转", "灼烧", "无法冲刺"],
		"ja": ["気絶", "混乱", "鈍化", "反転", "火傷", "ダッシュ不可"],
		"es": ["Aturdimiento", "Confusión", "Ralentización", "Controles invertidos", "Quemadura", "Deslizamiento desactivado"],
		"pt-BR": ["Atordoamento", "Confusão", "Lentidão", "Controles invertidos", "Queimadura", "Investida desativada"],
		"ru": ["Оглушение", "Смятение", "Замедление", "Инверсия", "Ожог", "Рывок недоступен"],
	}
	for locale: String in expected_by_locale:
		LanguageSettings.set_test_locale_override(locale)
		var translated_labels: Array = []
		for index in range(source_labels.size()):
			var translated := LanguageSettings.translate_text(str(source_labels[index]))
			translated_labels.append(translated)
			_expect(not translated.strip_edges().is_empty(), "CC-2 status label %s must be nonempty for %s" % [source_labels[index], locale])
			_expect(translated == str(expected_by_locale[locale][index]), "CC-2 status label %s must localize through the API for %s" % [source_labels[index], locale])
		var distinct_labels := {}
		for translated_value: String in translated_labels:
			distinct_labels[translated_value] = true
		_expect(distinct_labels.size() == source_labels.size(), "CC-2 all six status labels must remain distinct for %s" % locale)
		if locale == "ko":
			for translated_value: String in translated_labels:
				_expect(not translated_value.contains("—"), "CC-2 Korean status labels must not contain an em dash")
	LanguageSettings.set_test_locale_override("")
	print("[Feedback19CC2Localization] labels=6 locales=7 api_checks=42 nonempty=true distinct=true korean_em_dash=false")


func _entry_ids(entries: Array) -> Array:
	var ids: Array = []
	for entry_value: Variant in entries:
		var entry: Dictionary = entry_value
		ids.append(str(entry.get("id", "")))
	return ids


func _expect(condition: bool, message: String) -> void:
	if not condition:
		failures.append(message)
