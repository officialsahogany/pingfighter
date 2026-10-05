extends RefCounted

# 산왕호령 연출 정면(2026-10-06 재작업). 잔나몽 수호령 스킬(lingpet_wild_roar_skill)과 탑 원숭이 숲 적 원숭이
# (tower_monkey_combat_state)가 같은 정면을 쓴다. 그림은 lingpet_wild_roar_fx_recipe.gd(박자·겹 설명도 거기 있다).
#   - 화면 섬광: 이 캔버스에 즉시 그린다(전장 변환 안, 풀블리드 세로 레터박스 띠까지 덮는다).
#   - 충격파·빛·바람결·잔해·공 꼬리: 프리웜이 만든 FX 호스트(lingpet_wild_roar_fx_host)에 발동 값과 배치를 넘긴다.
#     배치(game_offset·render_scale·이미 뽑힌 카메라 셰이크·폭)는 전장 그리기 패스가 캔버스 메타에 올려 둔 표면
#     (PLAYFIELD_DRAW_SURFACE_META, battle_playfield_draw_surface.gd 의 키)에서 읽는다. 셰이크를 다시 뽑지 않는다.
#     호스트가 아직 안 붙었거나(첫 부착은 지연이다) 없거나 표면이 없으면 같은 그림책을 이 캔버스에 즉시 그린다
#     (전장 변환을 그대로 받는다. 혼합만, 왜곡 없음 — 가산 겹은 FALLBACK_ADD_SCALE 로 낮춘다).
# 호스트 수명: prewarm() 이 만든다(그리기에서 만들지 않는다, GRT-063). 그리기는 붙이기만 한다. 캔버스와 함께 해제되면
# 그리기는 재생성을 요청만 하고, 스킬·탑 원숭이의 물리 틱(service_host)이 다음 틱에 노드만 다시 짓는다(텍스처·재질은
# 정적으로 남아 있다). 취소·리셋은 hide_effect() 로 내린다.

const Recipe := preload("res://scripts/lingpet/lingpet_wild_roar_fx_recipe.gd")
const FxHost := preload("res://scripts/lingpet/lingpet_wild_roar_fx_host.gd")
const WideFloor := preload("res://scripts/stages/common/wide_floor_extension.gd")
const BattleFxRegistry := preload("res://scripts/core/battle_detached_fx_host_registry.gd")
const BattleSceneOwnerReader := preload("res://scripts/core/battle_scene_owner_reader.gd")

# 전장 그리기 표면 메타 키(battle_playfield_draw_surface.gd META_KEY 와 같은 값, 씰이 대조한다). 스크립트를 preload 하지
# 않고 키만 읽어, 표면을 올리지 않는 빌드에서는 즉시 그리기 폴백으로 남는다.
const PLAYFIELD_DRAW_SURFACE_META := &"_battle_playfield_draw_surface"
const FALLBACK_ADD_SCALE := 0.55
const FLASH_COLOR := Color(1.0, 0.95, 0.84)
const FLASH_DRAW_SCALE := 0.42
const ATTACH_RETRY_FRAMES := 3

var _recipe: Object = Recipe.new()
var _host: Node = null
var _host_canvas: Object = null
var _attach_pending := false
var _attach_requested_frame := -1
var _host_rebuild_requested := false
var last_path := "none"
var last_fallback_draw_count := 0
var draw_call_count := 0
var host_sync_count := 0


func _notification(what: int) -> void:
	# RefCounted 해제 중에는 자기 함수를 부르지 않는다(멤버만 읽는다). 붙지 않은 호스트만 직접 해제한다(붙었으면 스코프가 정리).
	if what == NOTIFICATION_PREDELETE and _host != null and is_instance_valid(_host):
		if _host.get_parent() == null and not _attach_pending:
			_host.free()
		_host = null


func prewarm() -> void:
	Recipe.prewarm_textures()
	FxHost.prewarm_assets()
	_build_host_if_needed()


# 물리 틱(한가할 때)에서 부른다: 그리기가 요청한 호스트 재생성을 여기서만 한다.
func service_host() -> void:
	if not _host_rebuild_requested:
		return
	_host_rebuild_requested = false
	_build_host_if_needed()


func get_host() -> Node:
	return _host if _is_host_valid() else null


func get_recipe() -> Object:
	return _recipe


# 그리기 경로가 프레임마다 부른다(발동 전 한가할 때도): 호스트를 이 캔버스의 스크린 스코프에 붙인다(지연). 붙어 있으면 참.
func ensure_host_attached(canvas: CanvasItem) -> bool:
	if not (canvas is Node):
		return false
	if not _is_host_valid():
		_host = null
		_host_rebuild_requested = true
		return false
	var parent := canvas as Node
	if _host_canvas == canvas and _host.is_inside_tree() and BattleFxRegistry.is_host_on_canvas(_host, parent):
		_attach_pending = false
		return true
	var frame := Engine.get_process_frames()
	if _attach_pending and _host_canvas == canvas and frame - _attach_requested_frame < ATTACH_RETRY_FRAMES:
		return false
	_host_canvas = canvas
	_attach_pending = true
	_attach_requested_frame = frame
	_host.attach_to_canvas(parent, true)
	return false


func hide_effect() -> void:
	if _is_host_valid() and bool(_host.is_active()):
		_host.set_active(false)


func draw_wild_roar(
	canvas: CanvasItem,
	shake_offset: Vector2,
	field_size: Vector2,
	view: Object,
	screen_flash_state_alpha: float,
	screen_flash_draw_alpha_cap: float,
	letterbox_band: float = 0.0
) -> void:
	last_path = "none"
	last_fallback_draw_count = 0
	if canvas == null or view == null:
		return
	draw_call_count += 1
	var duration: float = maxf(0.001, float(view.duration))
	_draw_screen_flash(
		canvas,
		field_size,
		duration - float(view.elapsed),
		duration,
		screen_flash_state_alpha,
		screen_flash_draw_alpha_cap,
		letterbox_band
	)
	if ensure_host_attached(canvas):
		var surface := _peek_playfield_surface(canvas)
		if not surface.is_empty():
			var render_scale: float = maxf(0.01, float(surface.get("render_scale", 1.0)))
			var game_offset: Vector2 = _as_vector2(surface.get("game_offset", Vector2.ZERO))
			var camera_shake: Vector2 = _as_vector2(surface.get("shake_offset", Vector2.ZERO))
			var width: float = float(surface.get("width", field_size.x))
			var mirrored := BattleSceneOwnerReader.is_alice_mirror_active(surface.get("context_owner", null) as Object)
			_host.sync_cast(view, game_offset, render_scale, camera_shake + shake_offset, width, mirrored)
			host_sync_count += 1
			last_path = "host"
			return
	last_path = "fallback"
	last_fallback_draw_count += int(_recipe.draw_glow_layer(canvas, view, shake_offset, FALLBACK_ADD_SCALE))
	last_fallback_draw_count += int(_recipe.draw_ink_layer(canvas, view, shake_offset))
	last_fallback_draw_count += int(_recipe.draw_spark_layer(canvas, view, shake_offset, FALLBACK_ADD_SCALE))


# 화면 섬광: 발동 순간 따뜻한 흰빛이 번쩍이고 0.12 초 안에 사그라진다(예전 1.8 초 노란 덮개 대신).
# 풀블리드 세로 레터박스 띠까지 덮는다(스킬이 전장 단위 띠를 넘긴다). 상태 알파 × 섬광 곡선을 그리기 상한으로 자른다.
func _draw_screen_flash(
	canvas: CanvasItem,
	field_size: Vector2,
	vfx_timer: float,
	vfx_duration: float,
	state_alpha_cap: float,
	draw_alpha_cap: float,
	letterbox_band: float = 0.0
) -> void:
	var elapsed := maxf(0.0, vfx_duration - vfx_timer)
	var draw_alpha := minf(state_alpha_cap * Recipe.flash_amount(elapsed), draw_alpha_cap)
	if draw_alpha <= 0.002:
		return
	canvas.draw_rect(WideFloor.cover_rect_for_band(field_size, letterbox_band), Color(FLASH_COLOR, draw_alpha * FLASH_DRAW_SCALE), true)


static func _peek_playfield_surface(canvas: Object) -> Dictionary:
	if canvas == null or not canvas.has_meta(PLAYFIELD_DRAW_SURFACE_META):
		return {}
	var value: Variant = canvas.get_meta(PLAYFIELD_DRAW_SURFACE_META)
	return value if value is Dictionary else {}


func _build_host_if_needed() -> void:
	if _is_host_valid():
		return
	_host = FxHost.new()
	_host.prewarm_node_pipeline()
	_host_canvas = null
	_attach_pending = false
	_attach_requested_frame = -1


func _is_host_valid() -> bool:
	return _host != null and is_instance_valid(_host) and not _host.is_queued_for_deletion()


static func _as_vector2(value: Variant) -> Vector2:
	if value is Vector2:
		return value
	if value is Vector2i:
		return Vector2(value)
	return Vector2.ZERO
