extends SceneTree

const Stage7AkamuActorRenderer := preload("res://scripts/stages/stage7/stage7_akamu_actor_renderer.gd")
const Stage7AkamuBossActorRenderer := preload("res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd")
const Stage7AkamuVfxTextureCache := preload("res://scripts/stages/stage7/stage7_akamu_vfx_texture_cache.gd")

const EXPECTED_PATHS := {
	"idle": "res://assets/sprites/bosses/stage7_mukseon/mukseon_idle_chibi_hf_v2_4x6.png",
	"walk": "res://assets/sprites/bosses/stage7_mukseon/mukseon_walk_chibi_hf_v2_5x5.png",
	"hit": "res://assets/sprites/bosses/stage7_mukseon/mukseon_hit_chibi_hf_v2_5x5.png",
	"cast_shuriken": "res://assets/sprites/bosses/stage7_mukseon/mukseon_cast_shuriken_chibi_hf_v2_5x6.png",
	"cast_clone": "res://assets/sprites/bosses/stage7_mukseon/mukseon_cast_clone_chibi_hf_v2_5x6.png",
	"dash_left": "res://assets/sprites/bosses/stage7_mukseon/mukseon_dash_left_chibi_hf_v2_5x5.png",
	"dash_right": "res://assets/sprites/bosses/stage7_mukseon/mukseon_dash_right_chibi_hf_v2_5x5.png",
	"turn": "res://assets/sprites/bosses/stage7_mukseon/mukseon_turn_chibi_hf_v2_4x5.png",
	"stun": "res://assets/sprites/bosses/stage7_mukseon/mukseon_stun_chibi_hf_v2_5x8.png",
	"victory": "res://assets/sprites/bosses/stage7_mukseon/mukseon_victory_chibi_hf_v2_4x8.png",
	"victory_loop": "res://assets/sprites/bosses/stage7_mukseon/mukseon_victory_loop_chibi_hf_v2_6x8.png",
	"defeat": "res://assets/sprites/bosses/stage7_mukseon/mukseon_defeat_chibi_hf_v2_3x5.png",
	"defeat_slump": "res://assets/sprites/bosses/stage7_mukseon/mukseon_defeat_slump_chibi_hf_v2_3x6.png",
	"defeat_loop": "res://assets/sprites/bosses/stage7_mukseon/mukseon_defeat_loop_chibi_hf_v2_5x7.png",
}
# (columns, rows, frames) from docs/art_candidates/mukseon_chibi_highframe_20261005/mukseon_chibi_highframe_runtime_manifest_v2.json.
const EXPECTED_GRIDS := {
	"idle": Vector3i(4, 6, 21),
	"walk": Vector3i(5, 5, 25),
	"hit": Vector3i(5, 5, 25),
	"cast_shuriken": Vector3i(5, 6, 29),
	"cast_clone": Vector3i(5, 6, 29),
	"dash_left": Vector3i(5, 5, 25),
	"dash_right": Vector3i(5, 5, 25),
	"turn": Vector3i(4, 5, 19),
	"stun": Vector3i(5, 8, 40),
	"victory": Vector3i(4, 8, 32),
	"victory_loop": Vector3i(6, 8, 46),
	"defeat": Vector3i(3, 5, 13),
	"defeat_slump": Vector3i(3, 6, 17),
	"defeat_loop": Vector3i(5, 7, 35),
}
const MANIFEST_ANCHOR := Vector2(159.583, 268.333)

var _failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_verify_paths_and_grid()
	_verify_staged_child_prewarm()
	_verify_priority_and_native_walk_sheets()
	_verify_attack_plays_full_swing()
	_verify_shadow_clone_sprite_parity()
	_verify_loop_clocks_and_turn()
	_verify_result_reactions()
	_verify_source_contracts()
	if _failures.is_empty():
		print("stage7_akamu_sprite_runtime_smoke: ok")
		quit(0)
		return
	for failure in _failures:
		push_error(failure)
	quit(1)


func _verify_paths_and_grid() -> void:
	var renderer: Object = Stage7AkamuBossActorRenderer.new()
	var paths: Dictionary = renderer.get_debug_sheet_paths()
	_expect(paths.size() == EXPECTED_PATHS.size(), "Mukseon should expose exactly its fourteen high-frame sheet paths")
	for key_value in EXPECTED_PATHS:
		var key := str(key_value)
		var expected_path := str(EXPECTED_PATHS[key])
		_expect(str(paths.get(key, "")) == expected_path, "%s should use its Stage 7 dedicated path" % key)
		_expect(FileAccess.file_exists(expected_path), "%s runtime sheet should exist" % key)
		_expect(FileAccess.file_exists(expected_path + ".import"), "%s should ship its import settings" % key)
	var grid: Dictionary = renderer.get_debug_grid_contract()
	var grids: Dictionary = grid.get("motion_grids", {})
	_expect(grids.size() == EXPECTED_GRIDS.size(), "every Mukseon sheet should declare its grid")
	for key_value in EXPECTED_GRIDS:
		var key := str(key_value)
		_expect(grids.get(key, Vector3i.ZERO) == EXPECTED_GRIDS[key], "%s grid should match the pack manifest" % key)
	_expect(grid.get("draw_size", Vector2.ZERO) == Vector2(128.0, 128.0), "the body rect stays 128x128 for the wind shield, clones and status overlays")
	_expect(is_equal_approx(float(grid.get("source_cell_size", 0.0)), 320.0), "cells are the 768px camera at 320px")
	_expect((grid.get("source_ground_anchor", Vector2.ZERO) as Vector2).distance_to(MANIFEST_ANCHOR) < 0.01, "the feet anchor should be the manifest's runtime ground anchor")
	# 한 배율·한 발 앵커: 몸 중심 (200,100) 이면 기준 자세 발은 그 55px 아래에 온다.
	var cell_scale := float(grid.get("cell_draw_size", 0.0)) / 320.0
	var sheet_rect: Rect2 = renderer.get_debug_sheet_target_rect(Vector2(200.0, 100.0), Vector2(128.0, 128.0))
	var feet: Vector2 = sheet_rect.position + MANIFEST_ANCHOR * cell_scale
	_expect(feet.distance_to(Vector2(200.0, 155.0)) < 0.01, "the anchor feet should land 55px below the body centre, got %s" % str(feet))
	_expect(sheet_rect.size.is_equal_approx(Vector2(144.0, 144.0)), "every cell draws at one 144px size, got %s" % str(sheet_rect.size))
	var small: Rect2 = renderer.get_debug_sheet_target_rect(Vector2(200.0, 100.0), Vector2(64.0, 64.0))
	var small_feet: Vector2 = small.position + MANIFEST_ANCHOR * cell_scale * 0.5
	_expect(small.size.is_equal_approx(Vector2(72.0, 72.0)) and small_feet.distance_to(Vector2(200.0, 127.5)) < 0.01, "dwarf shrink scales the cell and the feet offset with the body")


func _verify_staged_child_prewarm() -> void:
	var renderer: Object = Stage7AkamuBossActorRenderer.new()
	var initial_status: Dictionary = renderer.get_asset_status()
	_expect(not bool(initial_status.get("prewarm_complete", true)), "fresh Akamu renderer should not report prewarm complete")
	_expect(bool(initial_status.get("uses_code_native_placeholder", false)), "code fallback should be limited to the prewarm window")
	for step in range(EXPECTED_PATHS.size()):
		var done: bool = bool(renderer.prewarm_assets_step())
		var textures_value: Variant = renderer.get("_textures")
		var texture_count := (textures_value as Dictionary).size() if textures_value is Dictionary else -1
		_expect(texture_count == step + 1, "boss prewarm step %d should load exactly one texture" % step)
		_expect(done == (step == EXPECTED_PATHS.size() - 1), "boss prewarm completion should follow the last sheet")
	var status: Dictionary = renderer.get_asset_status()
	_expect(bool(status.get("prewarm_complete", false)), "Mukseon prewarm should complete after one step per sheet")
	_expect(bool(status.get("generated_art_loaded", false)), "every promoted Mukseon sheet should load")
	_expect(not bool(status.get("uses_code_native_placeholder", true)), "code fallback should switch off after prewarm")
	for key_value in EXPECTED_PATHS:
		var key := str(key_value)
		_expect(bool(status.get("stage7_akamu_" + key, false)), "%s asset status should be truthful after prewarm" % key)
		var textures: Dictionary = renderer.get("_textures")
		var texture_value: Variant = textures.get(key, null)
		_expect(texture_value is Texture2D, "%s should load as Texture2D" % key)
		if texture_value is Texture2D:
			var expected_grid: Vector3i = EXPECTED_GRIDS[key]
			_expect((texture_value as Texture2D).get_size() == Vector2(expected_grid.x, expected_grid.y) * 320.0, "%s should match its declared grid of 320px cells" % key)
			# load_texture 는 개발 실행에서 원본 PNG 를 비압축 ImageTexture 로 푼다(홍련 실측 VRAM 4배, 7f99f3f10).
			_expect(not (texture_value is ImageTexture), "%s should be the imported BPTC texture, not a decoded ImageTexture" % key)
	_expect(renderer.get_debug_source_rect("idle", 0) == Rect2(0.0, 0.0, 320.0, 320.0), "idle cell 0 should be the first 320px cell")
	_expect(renderer.get_debug_source_rect("idle", 20) == Rect2(0.0, 1600.0, 320.0, 320.0), "idle cell 20 should be row 5, column 0 of its 4x6 grid")
	_expect(renderer.get_debug_source_rect("idle", 99) == renderer.get_debug_source_rect("idle", 22), "cells past the declared count clamp to the last cell")

	var actor: Object = Stage7AkamuActorRenderer.new()
	# 2026-07-11 프레임드랍 수정: 부모 스텝 체인 = 보스 시트(스텝당 1장) 뒤에
	# 플레이필드 VFX bake-once 텍스처(스텝당 1장)가 이어진다. 핫패스 lazy
	# bake 금지 계약이라 완료 보고는 마지막 bake 스텝에서만 나와야 한다.
	Stage7AkamuVfxTextureCache.debug_clear()
	var vfx_steps: int = Stage7AkamuVfxTextureCache.BAKE_KEYS.size()
	var total_steps: int = EXPECTED_PATHS.size() + vfx_steps
	for step in range(total_steps):
		var done: bool = bool(actor.prewarm_assets_step())
		var child: Object = actor.get("boss_renderer")
		var child_textures_value: Variant = child.get("_textures")
		var child_texture_count := (child_textures_value as Dictionary).size() if child_textures_value is Dictionary else -1
		_expect(
			child_texture_count == mini(step + 1, EXPECTED_PATHS.size()),
			"actor prewarm should delegate one texture at a time to its boss child"
		)
		_expect(
			done == (step == total_steps - 1),
			"actor prewarm should finish only after boss sheets plus playfield VFX bake steps"
		)
	_expect(
		Stage7AkamuVfxTextureCache.is_ready(),
		"actor prewarm chain should leave the playfield VFX blit textures baked"
	)
	var actor_status: Dictionary = actor.get_imagegen_asset_status()
	_expect(bool(actor_status.get("generated_art_loaded", false)), "actor facade should publish its boss child's loaded status")


func _verify_attack_plays_full_swing() -> void:
	# 공 받아치기(묵선 v2): 0.20초 공격 창 진행도에 25칸 왕복(웅크림 → 먹빛 초승달 휘두르기 → 기준 자세)을 매핑한다.
	# 창이 끝날 때 마지막 칸(기준 자세 복귀)에 닿아야 스윙이 잘리지 않는다(사용자 리포트 "공격 모션이 잘려보임").
	var renderer: Object = Stage7AkamuBossActorRenderer.new()
	var total := 0.20
	var base := {
		"stage7_akamu_boss_attack_active": true,
		"stage7_akamu_boss_attack_total": total,
		"stage7_akamu_boss_attack_source": "boss_paddle_hit",
		"stage7_akamu_boss_attack_remaining": total,
	}
	var start_pose: Dictionary = renderer.get_debug_selected_pose(base)
	_expect(str(start_pose.get("key", "")) == "hit", "the boss attack window should select the fan strike sheet")
	_expect(int(start_pose.get("frame", -1)) == 0, "the strike should begin on its first coil cell")
	base["stage7_akamu_boss_attack_remaining"] = total * 0.52
	_expect(_pose_frame(renderer, base) == 12, "the crouched swat after the backhand ink crescent (cell 12) should land mid-window")
	base["stage7_akamu_boss_attack_remaining"] = 0.0005
	_expect(_pose_frame(renderer, base) == 24, "the strike must play through the recovery to its last cell")
	var prev := -1
	for i in range(11):
		base["stage7_akamu_boss_attack_remaining"] = total * (1.0 - float(i) / 10.0)
		var f := _pose_frame(renderer, base)
		_expect(f >= prev, "strike cells should advance monotonically across the window (step %d)" % i)
		prev = f
	# 공용 공 접촉 진행도가 있으면 그것을 쓴다: 접촉 순간(0.5)이 휘두르는 칸이다.
	_expect(_pose_frame(renderer, {"boss_hit_active": true, "boss_hit_progress": 0.5}) == 12, "the shared contact moment should meet the swipe cell")
	_expect(_pose_frame(renderer, {"boss_hit_active": true, "boss_hit_progress": 0.999}) == 24, "the shared contact clock should end on the recovered anchor")
	# 표창: 시전(0.30초) 동안 부채 방패 준비(0-9칸), 표창이 날아가는 공격 창(출처 shuriken) 동안 10칸부터.
	var throw_window := {
		"stage7_akamu_boss_attack_active": true,
		"stage7_akamu_boss_attack_source": "shuriken",
		"stage7_akamu_boss_attack_total": total,
		"stage7_akamu_boss_attack_remaining": total,
	}
	_expect(_pose_key(renderer, throw_window) == "cast_shuriken", "the throw window should keep the throwing-star sheet")
	_expect(_pose_frame(renderer, throw_window) == 13, "the throw window should start on the release cell")
	throw_window["stage7_akamu_boss_attack_remaining"] = 0.0005
	_expect(_pose_frame(renderer, throw_window) == 28, "the throw window should end on the rise back to the anchor")
	var charging := {"stage7_akamu_shuriken_casting": true}
	_expect(_pose_key(renderer, charging) == "cast_shuriken" and _pose_frame(renderer, charging) < 13, "the charging cast should show the fan guard cells")


func _verify_priority_and_native_walk_sheets() -> void:
	var renderer: Object = Stage7AkamuBossActorRenderer.new()
	var context := {
		"boss_defeat_active": true,
		"boss_victory_active": true,
		"active_item_boss_stun_active": true,
		"boss_dash_active": true,
		"stage7_akamu_clone_casting": true,
		"stage7_akamu_boss_attack_active": true,
		"boss_is_walking": true,
		"boss_facing": -1,
	}
	_expect(_pose_key(renderer, context) == "defeat", "defeat should outrank every Mukseon pose")
	context["boss_defeat_active"] = false
	_expect(_pose_key(renderer, context) == "victory", "victory should outrank stun, dash, casts, strikes and walk")
	context["boss_victory_active"] = false
	_expect(_pose_key(renderer, context) == "stun", "stun should outrank dash, casts, strikes and walk")
	context["active_item_boss_stun_active"] = false
	_expect(_pose_key(renderer, context) == "dash_left", "a left-facing dash should outrank casts and strikes with the left dash sheet")
	context["boss_dash_active"] = false
	_expect(_pose_key(renderer, context) == "cast_clone", "the clone cast should outrank the plain strike")
	context["stage7_akamu_clone_casting"] = false
	_expect(_pose_key(renderer, context) == "hit", "the strike should outrank walk")
	context["stage7_akamu_boss_attack_active"] = false
	var walk_pose: Dictionary = renderer.get_debug_selected_pose(context)
	_expect(str(walk_pose.get("key", "")) == "walk", "movement should use the one frontal walk sheet")
	_expect(not walk_pose.has("flip_h"), "the frontal walk must not request runtime mirroring")
	context["boss_facing"] = 1
	_expect(_pose_key(renderer, context) == "walk", "both directions should share the frontal walk")
	context["boss_is_walking"] = false
	_expect(_pose_key(renderer, context) == "idle", "idle should remain the final priority fallback")
	var paths: Dictionary = renderer.get_debug_sheet_paths()
	_expect(not paths.has("walk_left") and not paths.has("walk_right") and not paths.has("attack"), "the retired directional walk and attack sheets should be gone")

	var cloud_pre_context := {
		"stage7_akamu_cloud_dash_active": true,
		"stage7_akamu_cloud_dash_phase": "pre",
	}
	_expect(_pose_key(renderer, cloud_pre_context) == "cast_clone", "the cloud veil precast should raise the fan like the clone seal, not dash")
	# 돌진 진행도: 기울여 들어가기 → 낮은 돌진 → 일어서기 (오른쪽 6/13/6칸).
	_expect(_pose_frame(renderer, {"stage7_akamu_escape_active": true, "stage7_akamu_escape_progress": 0.0}) == 0, "a dash should start leaning in")
	var lunge := _pose_frame(renderer, {"stage7_akamu_escape_active": true, "stage7_akamu_escape_progress": 0.5})
	_expect(lunge >= 6 and lunge < 19, "mid-dash should hold the low lunge cells")
	_expect(_pose_frame(renderer, {"stage7_akamu_escape_active": true, "stage7_akamu_escape_progress": 0.999}) == 24, "a dash should end standing back up")
	_expect(
		_pose_frame(renderer, {"stage7_akamu_cloud_dash_phase": "down", "stage7_akamu_cloud_phase_progress": 1.0})
			== _pose_frame(renderer, {"stage7_akamu_cloud_dash_phase": "up", "stage7_akamu_cloud_phase_progress": 0.0}),
		"the cloud dive should hand over from descent to ascent on the same lunge cell"
	)
	var no_progress := _pose_frame(renderer, {"boss_dash_active": true, "stage7_akamu_superspeed_dash_direction": 1})
	_expect(no_progress >= 6 and no_progress < 19, "a dash without progress should loop the held lunge")
	_expect(_pose_key(renderer, {"stage7_akamu_cloud_dash_phase": "down"}) == "dash_right", "cloud descent should use the facing-side dash sheet")
	_expect(_pose_key(renderer, {"stage7_akamu_cloud_dash_phase": "up"}) == "dash_right", "cloud ascent should use the facing-side dash sheet")
	_expect(_pose_key(renderer, {"stage7_akamu_escape_active": true}) == "dash_right", "escape travel should use the facing-side dash sheet")
	_expect(
		_pose_key(renderer, {
			"boss_dash_active": true,
			"stage7_akamu_superspeed_dash_direction": -1,
		}) == "dash_left",
		"superspeed dash direction should pick the matching native dash sheet"
	)
	_expect(
		_pose_key(renderer, {
			"status_boss_stun_active": true,
			"stage7_akamu_cloud_dash_phase": "down",
			"stage7_akamu_boss_attack_active": true,
		}) == "stun",
		"shared status stun should outrank Stage 7 dash and attack poses"
	)


func _verify_shadow_clone_sprite_parity() -> void:
	var actor: Object = Stage7AkamuActorRenderer.new()
	var playfield: Object = actor.get("playfield_renderer")
	var boss: Object = actor.get("boss_renderer")
	var context := {"boss_pos": Vector2(330.0, 25.0)}
	_expect(
		str(playfield.get_debug_clone_render_mode(context)) == "placeholder",
		"clone rendering should stay on the code fallback until the boss sheets prewarm"
	)
	actor.prewarm_assets()
	_expect(
		str(playfield.get_debug_clone_render_mode(context)) == "sprite",
		"prewarmed Stage 7 clones must render the live boss sprite frame, not the placeholder box"
	)
	var spec: Dictionary = boss.get_shadow_clone_frame_spec(context)
	_expect(spec.get("texture", null) is Texture2D, "clone frame spec should carry the live sheet texture")
	var pose: Dictionary = boss.get_debug_selected_pose(context)
	var cell_rect: Rect2 = boss.get_debug_source_rect(str(pose.get("key", "idle")), int(pose.get("frame", 0)))
	# 분신은 지금 칸에서 몸 사각형(128)에 해당하는 정사각 영역만 복제해 몸과 같은 크기·자리에 그린다.
	var box: Rect2 = boss.get_debug_grid_contract().get("body_box", Rect2())
	var expected_rect := Rect2(cell_rect.position + box.position, box.size)
	_expect(
		spec.get("source_rect", Rect2()) == expected_rect and expected_rect.size.x > 0.0,
		"clone frame spec should mirror the body box of the boss's live pose cell"
	)
	_expect(Rect2(Vector2.ZERO, Vector2(320.0, 320.0)).encloses(box), "the body box should stay inside one cell")
	_expect(is_equal_approx(box.size.x * 144.0 / 320.0, 128.0), "the body box should map onto the 128px body rect at the cell scale")
	var tint_value: Variant = spec.get("tint", null)
	_expect(
		tint_value is Color
			and (tint_value as Color).is_equal_approx(Color(150.0 / 255.0, 150.0 / 255.0, 180.0 / 255.0)),
		"clone tint should keep the legacy BLEND_RGBA_MULT(150,150,180) parity"
	)
	var orphan_script := load("res://scripts/stages/stage7/stage7_akamu_playfield_renderer.gd") as GDScript
	var orphan: Object = orphan_script.new()
	_expect(
		str(orphan.get_debug_clone_render_mode(context)) == "placeholder",
		"an unwired playfield renderer must not claim the sprite path"
	)


func _verify_source_contracts() -> void:
	var boss_source := FileAccess.get_file_as_string("res://scripts/stages/stage7/stage7_akamu_boss_actor_renderer.gd")
	var sprite_draw_source := _source_section(boss_source, "func _draw_sprite_pose(", "func _get_cell_rect(")
	var draw_source := _source_section(boss_source, "func draw(", "func get_asset_status(")
	_expect(sprite_draw_source.find("_draw_flipped") < 0, "Akamu runtime sprite draw should not mirror native directional art")
	_expect(sprite_draw_source.find("SUPERSPEED_SPRITE_MODULATE") >= 0, "Akamu sprite draw should preserve the Superspeed tint")
	_expect(sprite_draw_source.find("stage7_akamu_boss_ball_intangible") >= 0, "Akamu sprite draw should preserve intangibility alpha feedback")
	# 2026-07-11 라이브 QA: 코드-네이티브 팔/검격 오버레이가 승격된 공격
	# 시트 위에 겹치면 원본에 없는 V자 잔상이 붙는다. 오버레이는 프리웜 전
	# 플레이스홀더 액터 전용으로만 남아야 한다.
	_expect(
		sprite_draw_source.find("_draw_attack_pose") < 0,
		"promoted attack sheet must not stack the placeholder arm/slash overlay"
	)
	var placeholder_source := _source_section(boss_source, "func _draw_placeholder_actor(", "func _draw_attack_pose(")
	_expect(
		placeholder_source.find("_draw_attack_pose") >= 0,
		"pre-prewarm placeholder actor should keep the code-native attack overlay fallback"
	)
	# 2026-07-11 파리티: 무형(intangible) 피드백은 반투명 알파 전용 — 128셀
	# 크기의 펄스 사각 아웃라인("사각 그리드" 리포트)은 재도입 금지.
	_expect(
		boss_source.find("grow(3.0 + phase") < 0,
		"intangible feedback must stay alpha-only (no pulsing cell-sized outline box)"
	)
	_expect(draw_source.find("boss_paddle_shrink_scale") >= 0, "Akamu actor should preserve dwarf-centered shrink")
	_expect(draw_source.find("if not _assets_prewarmed") >= 0, "code fallback should be gated to unfinished prewarm")
	# 2026-07-11 원본 파리티: 내구 점 카운터 오버레이는 원본에 없어 제거됨 —
	# 오라 strength 약화(playfield)가 유일한 내구 피드백이다.
	_expect(draw_source.find("_draw_wind_aura_durability") < 0, "legacy-absent durability pip overlay must stay removed")

	var actor_source := FileAccess.get_file_as_string("res://scripts/stages/stage7/stage7_akamu_actor_renderer.gd")
	var actor_prewarm_source := _source_section(actor_source, "func prewarm_assets_step(", "func reset(")
	_expect(actor_prewarm_source.find("boss_renderer.prewarm_assets_step") >= 0, "Stage 7 actor prewarm should delegate to the boss child")
	_expect(actor_prewarm_source.find("boss_renderer.prewarm_assets()") < 0 or actor_prewarm_source.find("has_method(\"prewarm_assets_step\")") >= 0, "child staged prewarm should be preferred over a synchronous fallback")


func _verify_loop_clocks_and_turn() -> void:
	var renderer: Object = Stage7AkamuBossActorRenderer.new()
	var textures := {"turn": PlaceholderTexture2D.new()}
	renderer.set("_textures", textures)
	# 반복은 렌더러 시계: 정지 21칸이 1.25초에 한 바퀴.
	_expect(_pose_frame(renderer, {}) == 0, "idle should start on its first cell")
	renderer.set("_idle_time", 0.6)
	_expect(_pose_frame(renderer, {}) == 10, "idle should advance by its loop clock")
	renderer.set("_idle_time", 1.25 + 0.6)
	_expect(_pose_frame(renderer, {}) == 10, "idle should loop every 1.25 s")
	renderer.set("_idle_time", 0.0)
	# 방향이 0.08초 넘게 바뀌면 회전, 짧게 바뀌었다 돌아오면 회전 없음.
	renderer.call("_update_motion_state", 0.016, 100.0, {})
	renderer.call("_update_motion_state", 0.016, 102.0, {})
	_expect(not bool(renderer.get("_turn_active")), "moving the way she already faces should not twirl")
	renderer.call("_update_motion_state", 0.04, 99.0, {})
	renderer.call("_update_motion_state", 0.03, 102.0, {})
	_expect(not bool(renderer.get("_turn_active")), "a reversal shorter than the hold should not twirl")
	renderer.call("_update_motion_state", 0.05, 99.0, {})
	renderer.call("_update_motion_state", 0.05, 96.0, {})
	_expect(bool(renderer.get("_turn_active")), "a held reversal should play the twirl")
	_expect(_pose_key(renderer, {"boss_is_walking": true}) == "turn", "the twirl should outrank walk")
	_expect(int(renderer.get("_facing")) == -1, "the twirl should land facing the new direction")
	for _i in range(12):
		renderer.call("_update_motion_state", 0.05, 96.0, {})
	_expect(not bool(renderer.get("_turn_active")), "the twirl should end after its duration")
	# 돌진처럼 몸을 가리는 포즈 중에 바뀐 방향은 회전 없이 조용히 바뀐다.
	renderer.call("reset")
	renderer.call("_update_motion_state", 0.016, 100.0, {})
	renderer.call("_update_motion_state", 0.05, 97.0, {"boss_dash_active": true})
	renderer.call("_update_motion_state", 0.05, 94.0, {"boss_dash_active": true})
	_expect(not bool(renderer.get("_turn_active")) and int(renderer.get("_facing")) == -1, "a reversal hidden by a dash should re-face without a late twirl")


func _verify_result_reactions() -> void:
	var renderer: Object = Stage7AkamuBossActorRenderer.new()
	var delay := float(Stage7AkamuBossActorRenderer.MATCH_DEFEAT_SLUMP_DELAY_SEC)
	var scoreboard_constants: Dictionary = (load("res://scripts/hud/scoreboard_state.gd") as GDScript).get_script_constant_map()
	_expect(is_equal_approx(delay, float(scoreboard_constants.get("SCOREBOARD_TOTAL_DURATION", -1.0)) + 0.05), "the sit-down should wait until the point's scoreboard has closed")
	var won := {"boss_victory_active": true, "boss_result_elapsed": 0.0}
	_expect(_pose_key(renderer, won) == "victory" and _pose_frame(renderer, won) == 0, "a won point should start the hop and fan flourish")
	won["boss_result_elapsed"] = 0.73
	_expect(_pose_frame(renderer, won) == 16, "the flourish should follow the result clock (32 cells over 1.44 s)")
	won["boss_result_elapsed"] = 1.5
	_expect(_pose_key(renderer, won) == "victory_loop", "after the flourish she should keep laughing on the loop")
	var lost := {"boss_defeat_active": true, "boss_result_elapsed": delay - 0.05}
	_expect(_pose_key(renderer, lost) == "defeat", "a lost point should end standing")
	lost["boss_result_elapsed"] = delay + 0.3
	_expect(_pose_key(renderer, lost) == "defeat_slump", "only the match-end loot phase should reach the sit-down")
	lost["boss_result_elapsed"] = delay + 1.0
	_expect(_pose_key(renderer, lost) == "defeat_loop", "after sitting down she should sulk on the loop")
	# 결과 소유자가 시계를 내지 않으면 렌더러 시계가 대신하고, 결과가 바뀌면 0부터 다시 잰다.
	var clocked: Object = Stage7AkamuBossActorRenderer.new()
	var ctx := {"boss_victory_active": true}
	clocked.call("_update_motion_state", 0.016, 100.0, ctx)
	for _i in range(8):
		clocked.call("_update_motion_state", 0.1, 100.0, ctx)
	_expect(_pose_frame(clocked, ctx) == 17, "without a published result clock the renderer's own clock should drive the flourish")
	var lost_ctx := {"boss_defeat_active": true}
	clocked.call("_update_motion_state", 0.1, 100.0, lost_ctx)
	_expect(_pose_key(clocked, lost_ctx) == "defeat" and _pose_frame(clocked, lost_ctx) == 0, "a new result should restart the renderer clock")


func _pose_frame(renderer: Object, context: Dictionary) -> int:
	return int(renderer.get_debug_selected_pose(context).get("frame", -1))


func _pose_key(renderer: Object, context: Dictionary) -> String:
	return str(renderer.get_debug_selected_pose(context).get("key", ""))


func _source_section(source: String, start_marker: String, end_marker: String) -> String:
	var start_index := source.find(start_marker)
	if start_index < 0:
		return ""
	var end_index := source.find(end_marker, start_index + start_marker.length())
	if end_index < 0:
		return source.substr(start_index)
	return source.substr(start_index, end_index - start_index)


func _expect(condition: bool, message: String) -> void:
	if not condition:
		_failures.append(message)
