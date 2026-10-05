extends RefCounted

# 초식 툴팁 미리보기 속 인물 = 실제 전투 시트의 한 칸(사용자 2026-10-05 "실제 전투 스프라이트").
# 전투 부팅 예열(battle_resources 02단계)이 고른 캐릭터의 몸 시트를 전부 읽어 두므로, 여기서는
# ProjectResourceLoader.get_cached_texture 로 엿보기만 한다(디스크 읽기·생성 없음, _draw 안전).
# 시트가 아직 없으면 빈 사전을 돌려주고, 호출자는 예전 절차 도식으로 그린다.
#
# anchor 는 칸 안의 발밑 기준점(칸 px)이다. 미리보기 장면은 발밑 좌표(cx, cy)를 넘기므로 그 점이 anchor 에
# 오도록 칸을 놓는다. 벽 매달리기는 몸 바깥 가장자리가 벽 쪽 10px(미리보기 1배 좌표) 밖에 오게 잡았다
# (장면이 wall_x 에서 10px 떨어진 곳을 발밑으로 준다). top 은 모든 칸을 합친 알파 상자 윗변(칸 px)이다.
# 실측: scratchpad sheet_bbox.py(알파 > 40 합집합), 2026-10-05.

const ProjectResourceLoader := preload("res://scripts/resources/project_resource_loader.gd")

const CELL_SIZE := 160.0
# 미리보기 1배 좌표에서 몸 키 약 40~44px(옛 도식 키와 비슷)가 되도록 고른 칸 배율.
const CHARACTER_SCALE := {
	"smasher": 0.38,
	"viper": 0.42,
	"commando": 0.42,
}
# 어두운 몸(세린)이 밤 배경에 묻히지 않게 몸 뒤에 까는 부드러운 빛(채움 원 3겹, 선 없음).
const CHARACTER_BACKLIGHT := {
	"smasher": Color(0.70, 0.82, 1.0),
	"viper": Color(0.70, 0.52, 1.0),
	"commando": Color(1.0, 0.80, 0.50),
}
# 겹당 알파(8겹). 세린은 검보라 옷이라 밤 배경에서 실루엣이 서도록 더 밝게 깐다.
const CHARACTER_BACKLIGHT_ALPHA := {
	"smasher": 0.024,
	"viper": 0.052,
	"commando": 0.022,
}

const SMASHER_DIR := "res://assets/sprites/smasher/"
const VIPER_DIR := "res://assets/sprites/characters/viper/"
const COMMANDO_DIR := "res://assets/sprites/characters/commando/painted/"

const POSES := {
	"smasher": {
		"idle": {"path": SMASHER_DIR + "hanmiryang_rear_cloud_idle_autosprite_v1_4x2_160_clean.png", "cols": 4, "frames": 8, "frame_ms": 120, "anchor": Vector2(80.0, 130.0), "top": 26.0},
		"attack_left": {"path": SMASHER_DIR + "hanmiryang_rear_cloud_attack_left_shield_bash_p2p_v1_4x4_160.png", "cols": 4, "frames": 16, "frame_ms": 60, "anchor": Vector2(80.0, 129.0), "top": 22.0},
		"attack_right": {"path": SMASHER_DIR + "hanmiryang_rear_cloud_attack_right_beopgu_smash_p2p_v1_4x4_160.png", "cols": 4, "frames": 16, "frame_ms": 60, "anchor": Vector2(80.0, 129.0), "top": 23.0},
		"walk_left": {"path": SMASHER_DIR + "hanmiryang_rear_cloud_walk_left_lean_p2p_v2_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 90, "anchor": Vector2(78.0, 128.0), "top": 28.0},
		"walk_right": {"path": SMASHER_DIR + "hanmiryang_rear_cloud_walk_right_lean_p2p_v2_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 90, "anchor": Vector2(82.0, 129.0), "top": 25.0},
		"dash_left": {"path": SMASHER_DIR + "hanmiryang_rear_cloud_dash_surf_left_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 70, "anchor": Vector2(80.0, 129.0), "top": 33.0},
		"dash_right": {"path": SMASHER_DIR + "hanmiryang_rear_cloud_dash_surf_right_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 70, "anchor": Vector2(80.0, 128.0), "top": 33.0},
		"wheel": {"path": SMASHER_DIR + "hanmiryang_pungun_cheonseonmu_spin_16f_4x4_160.png", "cols": 4, "frames": 16, "frame_ms": 50, "anchor": Vector2(80.0, 130.0), "top": 27.0},
		"void_charge": {"path": SMASHER_DIR + "hanmiryang_void_phantom_charge_autosprite_v2_4x4_160_clean.png", "cols": 4, "frames": 16, "frame_ms": 70, "anchor": Vector2(80.0, 129.0), "top": 28.0},
	},
	"viper": {
		"idle": {"path": VIPER_DIR + "serin_rear_idle_p2p_v2_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 120, "anchor": Vector2(82.0, 152.0), "top": 48.0},
		"wall_left": {"path": VIPER_DIR + "serin_rear_wall_cling_left_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 110, "anchor": Vector2(53.0, 153.0), "top": 61.0},
		"wall_right": {"path": VIPER_DIR + "serin_rear_wall_cling_right_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 110, "anchor": Vector2(105.0, 153.0), "top": 63.0},
		"fly_left": {"path": VIPER_DIR + "serin_rear_flying_kick_left_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 80, "anchor": Vector2(84.0, 152.0), "top": 77.0},
		"fly_right": {"path": VIPER_DIR + "serin_rear_flying_kick_right_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 80, "anchor": Vector2(80.0, 152.0), "top": 60.0},
		"fly_down": {"path": VIPER_DIR + "serin_rear_tumble_p2p_v3_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 70, "anchor": Vector2(78.0, 116.0), "top": 45.0},
		"kick_left": {"path": VIPER_DIR + "serin_rear_attack_left_kick_p2p_v2_4x4_160.png", "cols": 4, "frames": 16, "frame_ms": 60, "anchor": Vector2(80.0, 152.0), "top": 52.0},
		"kick_right": {"path": VIPER_DIR + "serin_rear_attack_right_kick_p2p_v2_4x4_160.png", "cols": 4, "frames": 16, "frame_ms": 60, "anchor": Vector2(80.0, 152.0), "top": 44.0},
		"slash_left": {"path": VIPER_DIR + "serin_rear_slash_left_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 80, "anchor": Vector2(80.0, 152.0), "top": 51.0},
		"slash_right": {"path": VIPER_DIR + "serin_rear_slash_right_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 80, "anchor": Vector2(80.0, 152.0), "top": 52.0},
		"blade_fire": {"path": VIPER_DIR + "serin_rear_blade_fire_p2p_v2_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 90, "anchor": Vector2(80.0, 152.0), "top": 50.0},
		"hover_left": {"path": VIPER_DIR + "serin_rear_hover_left_p2p_v2_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 100, "anchor": Vector2(82.0, 135.0), "top": 39.0},
		"hover_right": {"path": VIPER_DIR + "serin_rear_hover_right_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 100, "anchor": Vector2(78.0, 135.0), "top": 36.0},
		"dash_left": {"path": VIPER_DIR + "serin_rear_dash_slide_left_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 70, "anchor": Vector2(80.0, 152.0), "top": 53.0},
		"dash_right": {"path": VIPER_DIR + "serin_rear_dash_slide_right_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 70, "anchor": Vector2(80.0, 152.0), "top": 54.0},
		"throw": {"path": VIPER_DIR + "serin_rear_throw_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 90, "anchor": Vector2(80.0, 152.0), "top": 48.0},
	},
	"commando": {
		"idle": {"path": COMMANDO_DIR + "horan_rear_aim_idle_center_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 120, "anchor": Vector2(76.0, 152.0), "top": 51.0},
		"aim_left": {"path": COMMANDO_DIR + "horan_rear_aim_idle_left_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 120, "anchor": Vector2(80.0, 152.0), "top": 50.0},
		"aim_right": {"path": COMMANDO_DIR + "horan_rear_aim_idle_right_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 120, "anchor": Vector2(76.0, 152.0), "top": 50.0},
		"horn": {"path": COMMANDO_DIR + "horan_rear_horn_call_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 110, "anchor": Vector2(80.0, 152.0), "top": 49.0},
		"club": {"path": COMMANDO_DIR + "horan_rear_attack_club_strike_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 80, "anchor": Vector2(80.0, 152.0), "top": 46.0},
		"dash_left": {"path": COMMANDO_DIR + "horan_rear_dash_sprint_left_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 70, "anchor": Vector2(80.0, 153.0), "top": 52.0},
		"dash_right": {"path": COMMANDO_DIR + "horan_rear_dash_sprint_right_p2p_v1_4x2_160.png", "cols": 4, "frames": 8, "frame_ms": 70, "anchor": Vector2(80.0, 153.0), "top": 54.0},
	},
}
# 호란 뿔피리 나팔 끝(horn 자세, 칸 px). 소리 빛무리가 여기서 번진다.
const COMMANDO_HORN_BELL_CELL := Vector2(105.0, 50.0)


static func get_pose_spec(character: String, pose: String) -> Dictionary:
	var poses: Dictionary = POSES.get(character, {})
	if poses.is_empty():
		return {}
	var spec: Variant = poses.get(pose, null)
	if spec is Dictionary:
		return spec
	var idle: Variant = poses.get("idle", null)
	return idle if idle is Dictionary else {}


static func get_character_scale(character: String) -> float:
	return float(CHARACTER_SCALE.get(character, 0.42))


static func get_all_sheet_paths() -> Array[String]:
	var paths: Array[String] = []
	for character in POSES.keys():
		for pose in (POSES[character] as Dictionary).keys():
			var path := str(((POSES[character] as Dictionary)[pose] as Dictionary).get("path", ""))
			if not path.is_empty() and not paths.has(path):
				paths.append(path)
	return paths


# 그린 경우 {"rect": 몸 알파 상자의 화면 rect, "top": 윗변 y, "feet": 발밑, "scale": 칸 배율, "cell_origin": 칸 왼쪽 위}.
# options: alpha(0..1), tint(Color, 흰색이면 원색), progress(0..1, 주면 한 번 재생 동작의 그 순간 칸),
# frame(int, 고정 칸), time_ms(int, 반복 칸 시계), backlight(bool, 기본 true: 원색일 때만), shadow(bool, 기본 true).
func draw_actor(canvas: CanvasItem, character: String, pose: String, feet: Vector2, options: Dictionary = {}) -> Dictionary:
	if canvas == null:
		return {}
	var spec := get_pose_spec(character, pose)
	if spec.is_empty():
		return {}
	var texture: Texture2D = ProjectResourceLoader.get_cached_texture(str(spec.get("path", "")))
	if texture == null:
		return {}
	var scale := get_character_scale(character)
	var anchor: Vector2 = spec.get("anchor", Vector2(80.0, 152.0))
	var cols: int = maxi(1, int(spec.get("cols", 4)))
	var frames: int = maxi(1, int(spec.get("frames", 8)))
	var frame := _resolve_frame(spec, frames, options)
	@warning_ignore("integer_division")
	var source := Rect2(float(frame % cols) * CELL_SIZE, float(frame / cols) * CELL_SIZE, CELL_SIZE, CELL_SIZE)
	var cell_origin := feet - anchor * scale
	var dest := Rect2(cell_origin, Vector2(CELL_SIZE, CELL_SIZE) * scale)
	var alpha: float = clampf(float(options.get("alpha", 1.0)), 0.0, 1.0)
	var tint_value: Variant = options.get("tint", Color.WHITE)
	var tint: Color = tint_value if tint_value is Color else Color.WHITE
	var is_plain := tint.is_equal_approx(Color.WHITE)
	var top_y: float = cell_origin.y + float(spec.get("top", 40.0)) * scale
	var body_rect := Rect2(Vector2(feet.x - 11.0, top_y), Vector2(22.0, maxf(1.0, feet.y - top_y)))
	if bool(options.get("shadow", is_plain)) and alpha > 0.0:
		_draw_soft_ellipse(canvas, Vector2(feet.x, feet.y - 1.0), Vector2(15.0, 3.2), Color(0.0, 0.0, 0.0, 0.30 * alpha))
	if bool(options.get("backlight", is_plain)) and alpha > 0.0:
		var light: Color = CHARACTER_BACKLIGHT.get(character, Color.WHITE)
		var center := Vector2(feet.x, lerpf(top_y, feet.y, 0.45))
		var radius := maxf(10.0, (feet.y - top_y) * 0.70)
		# 바깥부터 8겹을 아주 옅게 쌓아 가장자리 없이 가운데로 갈수록 밝아지게 한다(원판처럼 보이지 않게).
		for layer in range(8):
			var r := radius * (1.0 - float(layer) / 8.0)
			canvas.draw_circle(center, r, Color(light.r, light.g, light.b, float(CHARACTER_BACKLIGHT_ALPHA.get(character, 0.028)) * alpha))
	var modulate := Color(1.0, 1.0, 1.0, alpha)
	if not is_plain:
		# 잔상·분신: 어두운 원화를 색으로 곱하면 묻히므로 1 을 넘는 곱으로 그 색 쪽으로 밝힌다.
		modulate = Color(0.30 + tint.r * 1.25, 0.30 + tint.g * 1.25, 0.30 + tint.b * 1.25, alpha)
	canvas.draw_texture_rect_region(texture, dest, source, modulate)
	return {
		"rect": body_rect,
		"top": top_y,
		"feet": feet,
		"scale": scale,
		"cell_origin": cell_origin,
		"frame": frame,
	}


static func cell_point_to_screen(drawn: Dictionary, cell_point: Vector2) -> Vector2:
	var origin: Vector2 = drawn.get("cell_origin", Vector2.ZERO)
	return origin + cell_point * float(drawn.get("scale", 1.0))


func _resolve_frame(spec: Dictionary, frames: int, options: Dictionary) -> int:
	if options.has("frame"):
		return clampi(int(options.get("frame", 0)), 0, frames - 1)
	if options.has("progress"):
		return clampi(int(floor(clampf(float(options.get("progress", 0.0)), 0.0, 1.0) * float(frames))), 0, frames - 1)
	var time_ms: int = int(options.get("time_ms", Time.get_ticks_msec()))
	var frame_ms: int = maxi(1, int(spec.get("frame_ms", 100)))
	@warning_ignore("integer_division")
	return (time_ms / frame_ms) % frames


func _draw_soft_ellipse(canvas: CanvasItem, center: Vector2, radius: Vector2, color: Color) -> void:
	# 바닥 그림자: 납작한 원 두 겹(선 없음). draw_set_transform 을 쓰지 않으려고 점을 직접 만든다(GRT-061).
	for layer in range(2):
		var grow := 1.0 + float(1 - layer) * 0.45
		var points := PackedVector2Array()
		for i in range(18):
			var angle := TAU * float(i) / 18.0
			points.append(center + Vector2(cos(angle) * radius.x * grow, sin(angle) * radius.y * grow))
		canvas.draw_colored_polygon(points, Color(color.r, color.g, color.b, color.a * (0.45 if layer == 0 else 1.0)))
