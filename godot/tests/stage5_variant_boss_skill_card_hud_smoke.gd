extends SceneTree

# 스테이지5 변형 보스(묵현·단홍) 초식 카드 HUD 연결 씰.
#
# 홍련 HUD 렌더러가 두 변형의 카드 3장씩에 대해
#   - 아이콘 비트맵(보스 자신의 FX/초상 셀)과 명시 그리드 소스 rect,
#   - 이름/트리거/쿨타임/설명 툴팁(기존 번역 키만 사용),
#   - 프리웜 단계에서의 선적재와 get_asset_status 계수
# 를 제공하는지, 그리고 결과 씬 config 빌더가 stage_boss_variant 를 보존하는지 확인한다.
# 음성 leg: 미지 카드 id 는 여전히 아이콘/툴팁 없음, 변형 없는 owner 는 빈 식별자.

const Hud := preload("res://scripts/stages/stage5/stage5_hongryun_boss_skill_hud_renderer.gd")
const MukhyeonState := preload("res://scripts/stages/stage5/stage5_mukhyeon_state.gd")
const DanhongState := preload("res://scripts/stages/stage5/stage5_danhong_state.gd")
const MukhyeonAssets := preload("res://scripts/stages/stage5/stage5_mukhyeon_assets.gd")
const DanhongAssets := preload("res://scripts/stages/stage5/stage5_danhong_assets.gd")
const ResultConfig := preload("res://scripts/core/stage_clear_result_scene_config_builder.gd")

var _failures: Array[String] = []


class VariantOwner:
	extends RefCounted
	var stage_boss_variant := ""
	var stage1_boss_variant := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var hud: RefCounted = Hud.new()
	hud.prewarm_assets()
	var expected_cells := {
		"mukhyeon_mirror_gate": Vector2(256.0, 256.0), "mukhyeon_shard_rain": Vector2(128.0, 256.0), "mukhyeon_tempered_hit": Vector2(256.0, 256.0),
		"danhong_ash_mark": Vector2(256.0, 256.0), "danhong_talisman_barrier": Vector2(96.0, 160.0), "danhong_samjae_burn": Vector2(256.0, 256.0),
	}
	for variant in ["mukhyeon", "danhong"]:
		var state: RefCounted = MukhyeonState.new() if variant == "mukhyeon" else DanhongState.new()
		var context := {"current_stage": 5, "stage_boss_variant": variant, "ball_active": true, "waiting_for_serve": false, "width": 1334.0}
		state.update(1.0 / 60.0, context)
		var skills: Array = state.get_hud_context().get("stage5_boss_skill_hud_skills", [])
		_expect(skills.size() == 3, "%s publishes three skill cards" % variant)
		for skill: Dictionary in skills:
			var id := str(skill.get("id", ""))
			var texture: Texture2D = hud._get_skill_texture(id)
			_expect(texture != null, "%s card icon resident: %s" % [variant, id])
			if texture != null:
				var rect: Rect2 = hud._get_skill_source_rect(id, texture)
				_expect(rect.size.is_equal_approx(expected_cells[id]), "%s source rect uses the explicit grid cell (%s) got %s" % [id, str(expected_cells[id]), str(rect.size)])
				_expect(Rect2(Vector2.ZERO, texture.get_size()).encloses(rect), "%s source rect stays inside its sheet" % id)
			var paths: Array = hud._get_skill_texture_paths(id)
			_expect(paths.size() == 1 and (paths[0] as String).begins_with("res://assets/sprites/stage5/%s/" % variant), "%s icon path points at the boss's own sheet" % id)
			var info: Dictionary = hud._get_tooltip_info(skill)
			_expect(not info.is_empty(), "%s tooltip info present" % id)
			_expect(str(info.get("name", "")) == str(skill.get("name", "")) and not str(info.get("name", "")).is_empty(), "%s tooltip name mirrors the published card name" % id)
			_expect(str(info.get("description", "")) == str(skill.get("description", "")) and not str(info.get("description", "")).is_empty(), "%s tooltip description mirrors the published copy" % id)
			_expect(str(info.get("trigger", "")) in ["자동", "보스 타격"], "%s tooltip trigger uses an existing translation key" % id)
			_expect(not str(info.get("cooldown", "")).is_empty(), "%s tooltip cooldown present" % id)
		_expect(hud._get_tooltip_info(skills[2]).get("trigger", "") == ("보스 타격" if variant == "mukhyeon" else "자동"), "%s third card trigger reflects trigger_type" % variant)
	var samjae := {"id": "danhong_samjae_burn", "name": "삼재소각", "description": "x", "cooldown_contract": "dependent_cycle", "cooldown_total": 9.0}
	_expect(str(hud._get_tooltip_info(samjae).get("cooldown", "")) == "결계 종료", "dependent-cycle card reads 결계 종료 instead of a timer")
	var mirror := {"id": "mukhyeon_mirror_gate", "name": "쌍경전이", "description": "x", "cooldown_total": 17.0}
	_expect(str(hud._get_tooltip_info(mirror).get("cooldown", "")) == "쿨타임 17초", "integer cooldown formats without a fraction")
	var mark := {"id": "danhong_ash_mark", "name": "잿불낙인", "description": "x", "cooldown_total": 6.5}
	_expect(str(hud._get_tooltip_info(mark).get("cooldown", "")) == "쿨타임 6.5초", "fractional cooldown keeps one decimal")
	_expect(int(hud.get_asset_status().get("variant_card_textures", 0)) == 6, "asset status counts all six variant card textures")
	var textures: Dictionary = hud.get("_textures")
	for skill_id: String in Hud.VARIANT_SKILL_CARD_SOURCES.keys():
		_expect(textures.has(hud._get_skill_texture_paths(skill_id)[0]), "prewarm step already resolved %s" % skill_id)
	_expect(hud._get_skill_texture("unknown_card") == null and hud._get_tooltip_info({"id": "unknown_card"}).is_empty(), "unknown card ids still have no icon or tooltip")
	_expect(hud._get_tooltip_info("mukhyeon_mirror_gate").is_empty(), "variant tooltip needs the published skill dictionary, not a bare id")
	_expect(hud._get_skill_texture("hongryun_fireball") != null and hud._get_tooltip_info({"id": "hongryun_fireball"}).get("name", "") == "홍련 화염구", "Hongryun cards unchanged")

	var builder: RefCounted = ResultConfig.new()
	var owner := VariantOwner.new()
	owner.stage_boss_variant = "danhong"
	_expect(str(builder.build_config(7, 0, 5, "smasher", {}, {}, owner, null).get("stage_boss_variant", "")) == "danhong", "result config preserves the stage-5 boss identity")
	owner.stage_boss_variant = "mukhyeon"
	_expect(str(builder.build_config(7, 0, 5, "smasher", {}, {}, owner, null).get("stage_boss_variant", "")) == "mukhyeon", "result config follows the owner's current variant")
	var stage1 := VariantOwner.new()
	stage1.stage1_boss_variant = "podo"
	stage1.stage_boss_variant = "dalji"
	_expect(str(builder.build_config(7, 0, 1, "smasher", {}, {}, stage1, null).get("stage_boss_variant", "")) == "podo", "stage 1 keeps its legacy owner key")
	_expect(str(builder.build_config(7, 0, 5, "smasher", {}, {}, RefCounted.new(), null).get("stage_boss_variant", "x")) == "", "owner without a variant yields an empty identity")

	if _failures.is_empty():
		print("stage5_variant_boss_skill_card_hud_smoke: ok")
		quit(0)
	else:
		for failure in _failures:
			push_error(failure)
		quit(1)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
