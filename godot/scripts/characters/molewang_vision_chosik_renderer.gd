extends RefCounted

## 지굴왕 비전 · 땅굴파기 그림. 시계와 자리는 molewang_vision_chosik_state 가 모두
## 소유하고, 여기서는 스냅샷을 붙이기만 한다.
##
## 흙 둔덕과 둥근 흙먼지는 프리웜에서 한 번 구운 조각이다(그리기 경로에서 이미지·텍스처
## 생성 없음). 선·윤곽 그리기 없이 덩어리 색면으로만 그린다(art_direction: 큰 색면,
## 절제된 디테일). 바위와 바위 파편은 지맥진동과 같은 바위 렌더러를 쓴다.
##
## 이펙트 단계(배우 다음)에서 흙 자국·땅속 머리·먼지·바위를 그린다. 가라앉고 솟는 몸 앞의
## 지면선 둔덕은 액터 렌더러가 몸을 자른 바로 그 선에 그린다(get_mound_texture 공유).

const Stage2PillarObstacleVisualRenderer := preload(
	"res://scripts/stages/stage2/stage2_pillar_obstacle_visual_renderer.gd"
)

const MOUND_TEXTURE_WIDTH := 128
const MOUND_TEXTURE_HEIGHT := 64
const DOT_TEXTURE_SIZE := 32
# 땅속 머리 둔덕(원본 _draw_underground_ripple 과 같은 크기·호흡).
const HEAD_WIDTH := 96.0
const HEAD_BASE_HEIGHT := 34.0
const HEAD_APEX_LIFT := 10.0
# 흙 자국 둔덕(원본 tunnel_mounds 와 같은 감쇠).
const MOUND_BASE_SIZE := Vector2(74.0, 24.0)
# 가라앉는·솟는 몸 앞 지면선 둔덕(액터 렌더러가 그린다). 패들 폭보다 조금 넓게 몸 아랫단을 덮는다.
const LIP_WIDTH_RATIO := 1.15
const LIP_HEIGHT := 34.0
const LIP_BELOW_GROUND := 10.0
# 지면선이 전장 아래 변 밖이면 둔덕이 보이는 자리까지 올린다.
const FIELD_BOTTOM_MARGIN := 6.0

static var _mound_texture: Texture2D = null
static var _dot_texture: Texture2D = null

var _rock_renderer: Object = Stage2PillarObstacleVisualRenderer.new()


func prewarm_assets() -> void:
	if _mound_texture == null:
		_mound_texture = _linear_canvas_texture(_bake_mound_image())
	if _dot_texture == null:
		_dot_texture = _linear_canvas_texture(_bake_dot_image())


func is_prewarmed() -> bool:
	return _mound_texture != null and _dot_texture != null


## 프리웜에서 구운 흙 둔덕 조각. 프리웜 전이면 null 이다(그리기 경로에서 굽지 않는다).
static func get_mound_texture() -> Texture2D:
	return _mound_texture


## 액터 렌더러가 몸을 자른 지면선(ground_y)에 둔덕을 그린다. 묻힐수록 둔덕이 부푼다.
static func draw_ground_lip(
	canvas: CanvasItem,
	center_x: float,
	ground_y: float,
	paddle_width: float,
	bury_ratio: float
) -> void:
	if canvas == null or _mound_texture == null:
		return
	var swell := 0.60 + 0.40 * clampf(bury_ratio, 0.0, 1.0)
	var size := Vector2(paddle_width * LIP_WIDTH_RATIO, LIP_HEIGHT * swell)
	var rect := Rect2(center_x - size.x * 0.5, ground_y + LIP_BELOW_GROUND - size.y, size.x, size.y)
	canvas.draw_texture_rect(_mound_texture, rect, false, Color(1.0, 1.0, 1.0, 1.0))


func draw(canvas: CanvasItem, snapshot: Dictionary, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if canvas == null:
		return
	var height := maxf(1.0, float(snapshot.get("height", 750.0)))
	var ground_limit := height - FIELD_BOTTOM_MARGIN
	if _mound_texture != null:
		_draw_mounds(canvas, snapshot, shake_offset, ground_limit)
		_draw_tunnel_head(canvas, snapshot, shake_offset, ground_limit)
	_draw_rocks(canvas, snapshot, shake_offset)
	if _dot_texture != null:
		_draw_particles(canvas, snapshot, shake_offset)


func _draw_mounds(canvas: CanvasItem, snapshot: Dictionary, shake_offset: Vector2, ground_limit: float) -> void:
	var mounds_value: Variant = snapshot.get("mounds", [])
	if not (mounds_value is Array):
		return
	for mound_value: Variant in mounds_value as Array:
		if not (mound_value is Dictionary):
			continue
		var mound: Dictionary = mound_value as Dictionary
		var life := maxf(0.001, float(mound.get("life", 1.25)))
		var ratio := clampf(float(mound.get("age", 0.0)) / life, 0.0, 1.0)
		var alpha := pow(1.0 - ratio, 1.2) * 0.92
		if alpha <= 0.01:
			continue
		var intensity := maxf(0.2, float(mound.get("intensity", 1.0)))
		var swell := 0.80 + 0.30 * minf(1.0, ratio * 4.0)
		# 흙 자국마다 크기·자리를 조금씩 흩어 줄 세운 반원처럼 보이지 않게 한다(고정 시드).
		var seed_value := int(mound.get("seed", 0))
		var jitter := float(seed_value % 13) / 12.0
		var size := MOUND_BASE_SIZE * intensity * swell * Vector2(0.86 + 0.28 * jitter, 0.90 + 0.20 * (1.0 - jitter))
		var ground := _clamp_ground(_as_vector2(mound.get("pos", Vector2.ZERO), Vector2.ZERO), ground_limit)
		ground.x += (float(seed_value % 9) - 4.0) * 1.5
		var rect := Rect2(
			ground.x - size.x * 0.5 + shake_offset.x,
			ground.y - size.y * 0.85 + shake_offset.y,
			size.x,
			size.y
		)
		canvas.draw_texture_rect(_mound_texture, rect, false, Color(1.0, 1.0, 1.0, alpha))


func _draw_tunnel_head(canvas: CanvasItem, snapshot: Dictionary, shake_offset: Vector2, ground_limit: float) -> void:
	var phase := str(snapshot.get("phase", "idle"))
	if phase != "travel" and phase != "return":
		return
	var time := float(snapshot.get("visual_time", 0.0))
	var head := _clamp_ground(_as_vector2(snapshot.get("tunnel_head", Vector2.ZERO), Vector2.ZERO), ground_limit)
	var direction := _as_vector2(snapshot.get("tunnel_direction", Vector2.ZERO), Vector2.ZERO)
	var center := head + Vector2(0.0, -HEAD_APEX_LIFT) + shake_offset
	var mound_height := HEAD_BASE_HEIGHT + sin(time * 12.0) * 3.0 + 5.0
	var size := Vector2(HEAD_WIDTH, mound_height)
	if direction != Vector2.ZERO:
		# 원본처럼 머리 뒤에 흙덩이 셋이 따라온다.
		for index in range(3):
			var diameter := float(18 - index * 4)
			var tail_center := center - direction * (HEAD_WIDTH * 0.5 + 8.0 + float(index) * 14.0)
			tail_center.y += sin(time * 15.0 + float(index) * 1.2) * 2.0
			var tail_size := Vector2(diameter, diameter * 0.55)
			var tail_alpha := maxf(0.0, 0.62 - float(index) * 0.16)
			canvas.draw_texture_rect(
				_mound_texture,
				Rect2(tail_center - tail_size * 0.5, tail_size),
				false,
				Color(1.0, 1.0, 1.0, tail_alpha)
			)
	canvas.draw_texture_rect(_mound_texture, Rect2(center - size * 0.5, size), false, Color(1.0, 1.0, 1.0, 0.96))


func _draw_particles(canvas: CanvasItem, snapshot: Dictionary, shake_offset: Vector2) -> void:
	var particles_value: Variant = snapshot.get("particles", [])
	if not (particles_value is Array):
		return
	for particle_value: Variant in particles_value as Array:
		if not (particle_value is Dictionary):
			continue
		var particle: Dictionary = particle_value as Dictionary
		var life := maxf(0.001, float(particle.get("life", 0.5)))
		var fade := 1.0 - clampf(float(particle.get("age", 0.0)) / life, 0.0, 1.0)
		if fade <= 0.01:
			continue
		var color: Color = particle.get("color", Color(0.6, 0.4, 0.2, 1.0))
		var size := maxf(1.0, float(particle.get("size", 3.0)))
		var kind := str(particle.get("kind", "dust"))
		var diameter := size * 2.0
		var alpha := fade * 0.85
		if kind == "dust":
			# 먼지는 퍼지며 커지고 옅어진다.
			diameter *= 1.0 + (1.0 - fade) * 1.4
			alpha = fade * 0.55
		elif kind == "spark":
			alpha = fade
		var pos := _as_vector2(particle.get("pos", Vector2.ZERO), Vector2.ZERO) + shake_offset
		canvas.draw_texture_rect(
			_dot_texture,
			Rect2(pos - Vector2(diameter, diameter) * 0.5, Vector2(diameter, diameter)),
			false,
			Color(color.r, color.g, color.b, color.a * alpha)
		)


func _draw_rocks(canvas: CanvasItem, snapshot: Dictionary, shake_offset: Vector2) -> void:
	var rock_assets := {
		"rock_texture": snapshot.get("rock_texture", null),
		"rock_source_regions": snapshot.get("rock_source_regions", []),
		"rock_debris_texture": snapshot.get("rock_debris_texture", null),
		"rock_debris_source_regions": snapshot.get("rock_debris_source_regions", []),
		"rock_fragment_life_sec": snapshot.get("rock_fragment_life_sec", 45.0 / 60.0),
	}
	var rocks_value: Variant = snapshot.get("rocks", [])
	if rocks_value is Array:
		for rock_value: Variant in rocks_value as Array:
			if rock_value is Dictionary:
				_rock_renderer.draw_rock(canvas, rock_value as Dictionary, shake_offset, rock_assets)
	var fragments_value: Variant = snapshot.get("rock_fragments", [])
	if fragments_value is Array:
		for fragment_value: Variant in fragments_value as Array:
			if fragment_value is Dictionary:
				_rock_renderer.draw_rock_fragment(canvas, fragment_value as Dictionary, shake_offset, rock_assets)


static func _clamp_ground(ground: Vector2, ground_limit: float) -> Vector2:
	return Vector2(ground.x, minf(ground.y, ground_limit))


static func _linear_canvas_texture(image: Image) -> Texture2D:
	var texture := CanvasTexture.new()
	texture.diffuse_texture = ImageTexture.create_from_image(image)
	# 전투 셸은 NEAREST 로 그린다. 조각은 몇 배로 늘어나므로 CanvasTexture 에 LINEAR 를
	# 걸어 가장자리를 부드럽게 두고 공유 CanvasItem 필터는 건드리지 않는다.
	texture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	return texture


## 흙 둔덕: 아래가 평평하고 위가 둥근 덩어리. 밑동은 짙은 흙, 꼭대기는 볕 받은 흙색이고
## 왼쪽 위에서 빛이 든다. 낮은 주파수 얼룩과 드문 흙덩이 점 몇 개만 둔다.
static func _bake_mound_image() -> Image:
	var image := Image.create(MOUND_TEXTURE_WIDTH, MOUND_TEXTURE_HEIGHT, false, Image.FORMAT_RGBA8)
	var dark := Color(0.29, 0.18, 0.09)
	var mid := Color(0.55, 0.36, 0.18)
	var light := Color(0.80, 0.60, 0.36)
	var half_width := float(MOUND_TEXTURE_WIDTH) * 0.5
	for y in range(MOUND_TEXTURE_HEIGHT):
		var from_bottom := (float(MOUND_TEXTURE_HEIGHT) - 0.5 - float(y)) / float(MOUND_TEXTURE_HEIGHT)
		for x in range(MOUND_TEXTURE_WIDTH):
			var nx := (float(x) + 0.5) / half_width - 1.0
			var profile := pow(maxf(0.0, 1.0 - nx * nx), 0.7) * 0.90 + 0.04 * sin(nx * 7.3 + 1.1)
			var inside := profile - from_bottom
			# 밑동은 땅으로 번진다(잘린 스티커처럼 납작한 아랫변을 만들지 않는다).
			var alpha := smoothstep(0.0, 0.07, inside) * smoothstep(0.0, 0.18, from_bottom)
			if alpha <= 0.0:
				image.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
				continue
			var rel := clampf(from_bottom / maxf(0.02, profile), 0.0, 1.0)
			var lit := clampf(rel * 0.85 - nx * 0.18 + 0.08, 0.0, 1.0)
			var color := dark.lerp(mid, smoothstep(0.0, 0.50, lit))
			color = color.lerp(light, smoothstep(0.55, 1.0, lit))
			var wash := 0.93 + 0.07 * sin(float(x) * 0.21 + float(y) * 0.33) * sin(float(y) * 0.17 - float(x) * 0.07)
			color = Color(color.r * wash, color.g * wash, color.b * wash)
			var speck := fposmod(sin(float(x) * 12.9898 + float(y) * 78.233) * 43758.5453, 1.0)
			if speck > 0.985 and rel < 0.85:
				color = color.darkened(0.30)
			# 밑동 두 줄은 땅에 묻힌 그늘로 조금 더 어둡게 둔다.
			if from_bottom < 0.06:
				color = color.darkened(0.18)
			image.set_pixel(x, y, Color(color.r, color.g, color.b, alpha))
	return image


## 둥근 먼지 조각: 흰색 원판, 가운데가 차고 가장자리로 부드럽게 사라진다. 그릴 때 색을 곱한다.
static func _bake_dot_image() -> Image:
	var image := Image.create(DOT_TEXTURE_SIZE, DOT_TEXTURE_SIZE, false, Image.FORMAT_RGBA8)
	var half := float(DOT_TEXTURE_SIZE) * 0.5
	for y in range(DOT_TEXTURE_SIZE):
		for x in range(DOT_TEXTURE_SIZE):
			var offset := (Vector2(float(x) + 0.5, float(y) + 0.5) - Vector2(half, half)) / half
			var distance_sq := offset.length_squared()
			var alpha := 0.0
			if distance_sq < 1.0:
				alpha = pow(1.0 - distance_sq, 1.5)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	return image


func _as_vector2(value: Variant, fallback: Vector2) -> Vector2:
	return value if value is Vector2 else fallback
