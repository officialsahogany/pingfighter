extends SceneTree

# Seals the per-card perk-choice descriptions (2026-07-09 request): the perk choice
# modal no longer shows one shared panel for the selected/hovered perk -- every
# perk's description is laid out at once in a column under its own card. Guards:
#  - _ensure_card_desc_cache() builds one entry per choice with a rest variant
#    (body = the friendly detail; MC-D 2026-09-12: scaling Mugong shows NO numeric
#    line at rest) and a prebuilt `hover` variant (rank rows 1..max_level with the
#    offered rank emphasized, then fine_print) that the card swaps to on mouse hover,
#  - training keeps its numeric accent at rest (no Mugong rank list exists for it),
#  - unlock/instant/gold perks skip the accent so the column does not repeat the card
#    name, and the level tag is never repeated (the card already shows it),
#  - the body falls back to `description` when `detail` collapses to the same text
#    (the non-Korean locale case),
#  - _wrap_text_px() respects the pixel width and the max-line cap,
#  - the wrap cache rebuilds only when the choice set / card width changes.

const RuntimePerkOverlayRenderer := preload("res://scripts/hud/runtime_perk_overlay_renderer.gd")
const LanguageSettings := preload("res://scripts/core/language_settings.gd")
const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")
const RewardBuilder := preload("res://scripts/tower_ascent/tower_reward_pick_offer_builder.gd")
const PerkCatalog := preload("res://scripts/characters/runtime_perk_catalog.gd")

class RewardCaptureFactory:
	extends "res://tools/tower_reward_pick_visual_qa.gd"
	func _init() -> void:
		pass

class AllUnlocked:
	extends RefCounted
	func is_unlocked(_content_type: String, _content_id: String) -> bool:
		return true

var _failed := false


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	# 비저장 locale 고정(표준): 저장형 set_language()는 실 user:// cfg를
	# 오염시킨다 — 테스트 override로 엔진 locale만 고정하고 종료 전 해제.
	LanguageSettings.set_test_locale_override(LanguageSettings.LANGUAGE_KOREAN)
	_test_cache_builds_per_choice()
	_test_training_keeps_numeric_accent_without_level()
	_test_detail_collapse()
	_test_unlock_shows_detail_only()
	_test_wrap_respects_width_and_lines()
	_test_wrap_breaks_long_single_token()
	_test_cache_rebuild_signature()
	_test_tower_reward_production_and_capture_accent()
	LanguageSettings.set_test_locale_override("")
	ProjectResourceLoader.clear_caches()
	# `_expect`의 quit(1)은 실행을 멈추지 않는다 — 게이트 없이 말미의 무조건
	# ok/quit(0)이 종료코드를 덮어써 실패가 GREEN으로 읽힌다(CLAUDE.md 공허-GREEN 변종).
	if _failed:
		quit(1)
		return
	print("perk_choice_per_card_description_smoke: ok")
	quit(0)


func _make_choices() -> Array:
	return [
		{
			# Scaling perk: accent = numeric stat, body = friendly detail. Real choices
			# always carry max_level (set by _build_level_choice); a scaling perk needs
			# max_level > 1 or its tag collapses to the single-perk "고유" wording.
			"name": "부메랑장인",
			"description": "넉백 +20%, 스턴 +20%, 발사속도 +15%",
			"descriptions": {
				1: "넉백 +10%, 스턴 +10%, 발사속도 +8%",
				2: "넉백 +20%, 스턴 +20%, 발사속도 +15%",
				3: "넉백 +30%, 스턴 +30%, 발사속도 +23%",
				4: "넉백 +40%, 스턴 +40%, 발사속도 +30%",
				5: "넉백 +50%, 스턴 +50%, 발사속도 +38%",
			},
			"detail": "액티브 아이템 부메랑이 강철 부메랑으로 바뀌어 더 강하게 던집니다.",
			"current_level": 1,
			"next_level": 2,
			"max_level": 5,
			"icon_color": Color(0.6, 0.8, 1.0),
		},
		{
			# Collapsed case: detail identical to description (non-Korean locale shape).
			"name": "요약퍽",
			"description": "같은 요약 문장입니다.",
			"detail": "같은 요약 문장입니다.",
			"current_level": 0,
			"next_level": 1,
			"max_level": 5,
			"icon_color": Color(1.0, 0.8, 0.4),
		},
		{
			# Skill manual (비급): no accent, body = the friendly detail only (the
			# `description` "빙혼비격 초식 비급" just restates the card name).
			"name": "빙혼비격 비급",
			"description": "빙혼비격 초식 비급",
			"detail": "게이지 420 이상에서 파워스매싱을 입력하면 공을 재발사하는 초식을 익힙니다.",
			"max_level": 1,
			"character_restriction": "smasher",
			"unlocks_skill": "ghost_shot",
			"icon_color": Color(0.5, 0.3, 0.7),
		},
	]


func _test_cache_builds_per_choice() -> void:
	var renderer: Object = RuntimePerkOverlayRenderer.new()
	renderer._ensure_card_desc_cache(_make_choices(), 250.0)
	var cache: Array = renderer._card_desc_cache
	_expect(cache.size() == 3, "cache must hold one entry per choice, got %d" % cache.size())
	var first: Dictionary = cache[0]
	# MC-D: at rest the scaling perk shows only the friendly detail; the numeric
	# stat moves into the hover variant (rank rows, offered rank emphasized).
	_expect((first.get("accent_lines", []) as Array).is_empty(), "scaling perk must NOT show a numeric line at rest (MC-D)")
	_expect(not (first.get("body_lines", []) as Array).is_empty(), "scaling perk must have a body (detail) line")
	var body_joined: String = " ".join(first.get("body_lines", []))
	_expect(body_joined.find("넉백") < 0 and body_joined.find("강철") >= 0, "rest body must be the friendly detail, not the numeric stat")
	var hover: Dictionary = first.get("hover", {})
	_expect(bool(hover.get("swaps", false)), "scaling perk must carry a hover variant")
	_expect(int(hover.get("rank_row_count", 0)) == 5, "hover variant must list every authored rank (max_level=5), got %d" % int(hover.get("rank_row_count", 0)))
	var hover_joined: String = " ".join(hover.get("lines", []))
	_expect(hover_joined.find("2성: 넉백 +20%") >= 0, "hover variant must carry the offered rank's numeric stat with its rank label: " + hover_joined)
	var offered_indices: Array = hover.get("offered_line_indices", [])
	_expect(not offered_indices.is_empty(), "hover variant must mark the offered rank rows")
	var offered_segments: Array = (hover.get("segment_lines", []) as Array)[int(offered_indices[0])]
	var all_emphasized := not offered_segments.is_empty()
	for segment_value in offered_segments:
		all_emphasized = all_emphasized and bool((segment_value as Dictionary).get("emphasized", false))
	_expect(all_emphasized, "offered rank row must be emphasized as a whole line (every segment)")
	var other_row_index := -1
	for line_index in range(int(hover.get("rank_line_count", 0))):
		if not offered_indices.has(line_index):
			other_row_index = line_index
			break
	_expect(other_row_index >= 0, "hover variant must also carry non-offered rank rows")
	if other_row_index >= 0:
		var plain := false
		for segment_value in (hover.get("segment_lines", []) as Array)[other_row_index]:
			plain = plain or not bool((segment_value as Dictionary).get("emphasized", false))
		_expect(plain, "non-offered rank rows keep body ink outside their numeric tokens")
	var collapsed_hover: Dictionary = (cache[1] as Dictionary).get("hover", {})
	_expect(not bool(collapsed_hover.get("swaps", false)), "collapsed summary perk without rank rows or fine_print must not swap on hover")


func _test_training_keeps_numeric_accent_without_level() -> void:
	var renderer: Object = RuntimePerkOverlayRenderer.new()
	# 실제 카드 문구와 같은 모양(정본: physique_training_catalog.build_card).
	var training := {
		"name": "유운보 수련",
		"description": "이동 속도 4% 증가",
		"detail": "좌우로 움직이는 속도가 빨라집니다. 무공 슬롯을 쓰지 않습니다.",
		"is_physique_training": true,
		"current_level": 0,
		"next_level": 0,
		"max_level": 0,
	}
	renderer._ensure_card_desc_cache([training], 250.0)
	var cached: Dictionary = renderer._card_desc_cache[0]
	var accent_joined: String = " ".join(cached.get("accent_lines", []))
	_expect(accent_joined.find("4% 증가") >= 0, "training must keep its numeric accent without a Mugong level")
	_expect(not (cached.get("body_lines", []) as Array).is_empty(), "training must keep the friendly detail as the body")

	# Five compact cards use a smaller font and a shorter body budget instead of
	# spilling their descriptions into adjacent columns.
	renderer._ensure_card_desc_cache([training, training, training, training, training], 126.0)
	var compact: Dictionary = renderer._card_desc_cache[0]
	_expect(int(compact.get("font_size", 0)) == 10, "compact five-card training copy should use the 10px floor")
	var compact_body: Array = compact.get("body_lines", []) as Array
	_expect(compact_body.size() <= 2, "compact five-card body must stay within two lines")
	# 줄 수만 세면 문장이 서술어 앞에서 잘려 나가도 통과한다(2026-08-06 리뷰 P2-③).
	# 버려진 텍스트가 있으면 마지막 줄이 잘림 표시로 끝나야 한다.
	var compact_joined: String = "".join(compact_body)
	var full_detail: String = str(training["detail"])
	var kept_everything: bool = compact_joined.replace(" ", "") == full_detail.replace(" ", "")
	_expect(
		kept_everything or compact_joined.ends_with("..."),
		"clipped compact copy must end with a truncation marker, got '%s'" % compact_joined
	)
	# 대조군: 넓은 카드에서는 잘리지 않으므로 잘림 표시가 붙으면 안 된다.
	var wide_joined: String = "".join(cached.get("body_lines", []) as Array)
	_expect(not wide_joined.ends_with("..."), "wide card body fits and must not be marked as clipped, got '%s'" % wide_joined)


func _test_detail_collapse() -> void:
	var renderer: Object = RuntimePerkOverlayRenderer.new()
	renderer._ensure_card_desc_cache(_make_choices(), 250.0)
	var second: Dictionary = renderer._card_desc_cache[1]
	_expect((second.get("accent_lines", []) as Array).is_empty(), "collapsed perk has no distinct numeric accent")
	_expect(not (second.get("body_lines", []) as Array).is_empty(), "collapsed perk still shows one body line")


func _test_unlock_shows_detail_only() -> void:
	var renderer: Object = RuntimePerkOverlayRenderer.new()
	renderer._ensure_card_desc_cache(_make_choices(), 250.0)
	var unlock: Dictionary = renderer._card_desc_cache[2]
	_expect((unlock.get("accent_lines", []) as Array).is_empty(), "manual perk must NOT accent the redundant 'X 초식 비급'")
	var body_joined: String = " ".join(unlock.get("body_lines", []))
	_expect(body_joined.find("재발사") >= 0, "manual perk body must be the friendly detail (how it works), not the redundant 'X 초식 비급'")


func _test_wrap_respects_width_and_lines() -> void:
	var renderer: Object = RuntimePerkOverlayRenderer.new()
	var font: Font = ThemeDB.fallback_font
	var text := "액티브 아이템 부메랑이 강철 부메랑으로 바뀌어 더 강하게 던지고 필드에도 더 자주 등장합니다."
	var max_px := 200.0
	var lines: Array = renderer._wrap_text_px(text, 11, max_px, 3)
	_expect(not lines.is_empty(), "wrap must produce at least one line")
	_expect(lines.size() <= 3, "wrap must honor the max-line cap, got %d" % lines.size())
	for line in lines:
		var width: float = font.get_string_size(str(line), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11).x
		# Every wrapped line must fit the column now -- the char-level fallback breaks even
		# a lone over-wide token, so there is no single-word overflow exemption anymore.
		_expect(width <= max_px + 1.0, "every wrapped line must fit column width: '%s' (%.1f > %.1f)" % [str(line), width, max_px])


func _test_wrap_breaks_long_single_token() -> void:
	var renderer: Object = RuntimePerkOverlayRenderer.new()
	var font: Font = ThemeDB.fallback_font
	# Space-less CJK run: no break spaces at all, so a space-only wrap would emit one
	# overflowing line. The char-level fallback must split it to fit the column.
	var text := "넉백스턴발사속도상승부메랑장인효과가지속적으로강화되어필드전체를제압하고안녕하세요반갑습니다여러분"
	var max_px := 120.0
	var lines: Array = renderer._wrap_text_px(text, 11, max_px, 4)
	_expect(lines.size() >= 2, "a long space-less CJK run must wrap onto multiple lines, got %d" % lines.size())
	_expect(lines.size() <= 4, "char-level wrap must still honor the max-line cap, got %d" % lines.size())
	for line in lines:
		var width: float = font.get_string_size(str(line), HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11).x
		_expect(width <= max_px + 1.0, "char-broken CJK line must fit the column: '%s' (%.1f > %.1f)" % [str(line), width, max_px])


func _test_cache_rebuild_signature() -> void:
	var renderer: Object = RuntimePerkOverlayRenderer.new()
	var choices := _make_choices()
	renderer._ensure_card_desc_cache(choices, 250.0)
	var sig_a: int = renderer._card_desc_cache_signature
	var cache_ref: Array = renderer._card_desc_cache
	# Same choices + width -> no rebuild (signature stable, same array instance).
	renderer._ensure_card_desc_cache(choices, 250.0)
	_expect(renderer._card_desc_cache_signature == sig_a, "identical inputs must not change the cache signature")
	_expect(is_same(renderer._card_desc_cache, cache_ref), "identical inputs must reuse the cached array (no rebuild)")
	# Different width -> rebuild.
	renderer._ensure_card_desc_cache(choices, 180.0)
	_expect(renderer._card_desc_cache_signature != sig_a, "a different card width must trigger a rebuild")


func _test_tower_reward_production_and_capture_accent() -> void:
	var catalog := PerkCatalog.new()
	var renderer := RuntimePerkOverlayRenderer.new()
	var all_data := catalog.get_all_perk_data()
	var original_hash := hash(all_data)
	var registry := RewardCaptureFactory.CaptureRegistry.new()
	registry.instances["tower_ascent_unlock_store"] = AllUnlocked.new()
	var generated := RewardBuilder.new()._build_mugong_choices(
		all_data, RewardCaptureFactory.CaptureOwner.new(), registry, {}
	)
	_expect(hash(all_data) == original_hash, "W1 candidate generation must preserve catalog data")
	var checked := 0
	var found_bulk := false
	for candidate in generated:
		var perk_id := str(candidate.get("id", ""))
		var description := str(candidate.get("description", ""))
		var detail := str(candidate.get("detail", ""))
		if not renderer._is_scaling_perk_choice(candidate) or detail.is_empty() or detail.strip_edges() == description.strip_edges():
			continue
		var probe := candidate.duplicate(true)
		if OS.get_environment("W1_EMPTY_ACCENT") == "1" and perk_id == "common_bulk_up":
			# Reverse leg: strip both the offered text and the authored rank table so
			# the hover variant has nothing to list. Production must never reach this.
			probe.erase("description")
			probe.erase("descriptions")
		renderer._ensure_card_desc_cache([probe], 353.0, null, 173.0)
		var row: Dictionary = renderer._card_desc_cache[0]
		# MC-D: the card face at rest shows only the detail; the numeric stat lives in
		# the hover variant as "<rank>: <stat>" rows with the offered rank emphasized.
		_expect((row.get("accent_lines", []) as Array).is_empty(), "MC-D rest variant must not carry a numeric line: " + perk_id)
		var hover: Dictionary = row.get("hover", {})
		var hover_lines: Array = hover.get("lines", [])
		_expect(bool(hover.get("swaps", false)) and not hover_lines.is_empty(), "W1_EMPTY_ACCENT_REJECTED production candidate=" + perk_id)
		_expect(int(hover.get("rank_row_count", 0)) >= int(candidate.get("max_level", 1)), "hover variant must list every authored rank: " + perk_id)
		var offered_indices: Array = hover.get("offered_line_indices", [])
		var offered_joined := ""
		for offered_index in offered_indices:
			offered_joined += str(hover_lines[int(offered_index)])
		_expect(offered_joined.replace(" ", "").ends_with(description.replace(" ", "")), "W1 offered rank row must preserve the offered numeric description: " + perk_id)
		_expect(bool(hover.get("fits_height", false)) and int(hover.get("discarded_line_count", -1)) == 0, "hover variant must fit the card description budget without discarding rows: " + perk_id)
		checked += 1
		if perk_id == "common_bulk_up":
			found_bulk = true
			_expect(description == "몸집 크기 6% 증가", "W1 iron body must offer level-one 6 percent")
			print("W1_PRODUCTION_PROBE " + JSON.stringify({"id": perk_id, "description": description, "hover_lines": hover_lines, "body_lines": row.get("body_lines", [])}))
	_expect(found_bulk and checked > 2, "W1 must probe actual catalog scaling candidates including iron body")
	# The old B5 fixture passed the raw catalog entry without resolving descriptions[1].
	# Its rest face is body-only like production; without next_level it offers rank 1.
	var raw := catalog.get_perk_data("common_bulk_up")
	renderer._ensure_card_desc_cache([raw], 353.0, null, 173.0)
	var raw_row: Dictionary = renderer._card_desc_cache[0]
	_expect((raw_row.get("accent_lines", []) as Array).is_empty(), "W1 old raw fixture must reproduce the body-only face")
	_expect(not (raw_row.get("body_lines", []) as Array).is_empty(), "W1 old raw fixture must still show body")
	print("W1_RAW_FIXTURE_PROBE " + JSON.stringify({"description": raw.get("description", ""), "accent_lines": raw_row.get("accent_lines", []), "body_lines": raw_row.get("body_lines", [])}))
	var factory := RewardCaptureFactory.new()
	var capture_choices := factory._build_general_choices()
	renderer._ensure_card_desc_cache(capture_choices, 353.0, null, 173.0)
	for index in range(2):
		var row: Dictionary = renderer._card_desc_cache[index]
		var capture_hover: Dictionary = row.get("hover", {})
		_expect(bool(capture_hover.get("swaps", false)) and int(capture_hover.get("rank_row_count", 0)) > 0, "W1_CAPTURE_EMPTY_ACCENT_REJECTED id=" + str(capture_choices[index].get("id", "")))
		_expect(int(capture_choices[index].get("next_level", 0)) == 1, "W1 capture fixture must carry the production offered level")
	factory.free()
	print("W1_STRUCTURE_PROBE scaling_candidates=%d capture_cards=2" % checked)


func _expect(condition: bool, message: String) -> void:
	if condition:
		return
	_failed = true
	push_error("perk_choice_per_card_description_smoke FAIL: " + message)
	ProjectResourceLoader.clear_caches()
	quit(1)
