extends RefCounted

const Stage1ContextReader := preload("res://scripts/stages/stage1/stage1_context_reader.gd")
const PlayerCustomizationOverlayRenderer := preload("res://scripts/characters/player_customization_overlay_renderer.gd")
const PlayerSocketGlowRenderer := preload("res://scripts/characters/player_socket_glow_renderer.gd")
const ViperAirborneRenderToggles := preload("res://scripts/core/viper_airborne_render_toggles.gd")
const CharacterTopdownRimShader := preload("res://shaders/character_topdown_rim.gdshader")
const ViperWallLeapBodyHeatShader := preload("res://shaders/viper_wall_leap_body_heat.gdshader")

const DEFAULT_PLAYER_DIRECTIONAL_WALK_GRID_COLS := 4
const DEFAULT_PLAYER_DIRECTIONAL_WALK_FRAME_COUNT := 8
const DEFAULT_PLAYER_DIRECTIONAL_DASH_GRID_COLS := 4
const DEFAULT_PLAYER_DIRECTIONAL_DASH_FRAME_COUNT := 8
# 한미량 활주 = 구름 서핑 돌진 시트(2026-09-20): 0~1 웅크림, 2 서핑 시작, 3~7 홀드 변주.
# 첫 66% 동안 0→7 로 들어가고 이후 7(돌진 완성)을 대시 끝까지 홀드한다.
const SMASHER_DASH_SEQUENCE_START_FRAME := 0
const SMASHER_DASH_HOLD_FRAME := 7
const SMASHER_DASH_HOLD_START_PROGRESS := 0.66
# 세린 활주 = 슬라이딩 태클: 0~7 로 미끄러져 들어간 뒤 마지막 프레임(태클 완성)을 대시가
# 끝날 때까지 홀드한다(사용자 2026-09-20 "최대한 마지막까지 길게 보이도록").
const VIPER_DASH_SEQUENCE_START_FRAME := 0
const VIPER_DASH_HOLD_FRAME := 7
const VIPER_DASH_HOLD_START_PROGRESS := 0.55
# 호란 활주 = 사냥꾼 스프린트 런지(2026-09-22): 진입 3프레임(0~2) 뒤 런지(3~7)를 홀드한다.
# 호란 시트는 0→7 진행 후 7 홀드(세린과 같은 계약, 55%).
const COMMANDO_DASH_SEQUENCE_START_FRAME := 0
const COMMANDO_DASH_HOLD_FRAME := 7
const COMMANDO_DASH_HOLD_START_PROGRESS := 0.55
# 벼리 활주 = 낮은 돌진(2026-09-28 새 시트): 0 은 대기 0 과 같은 선 자세, 2~4 에 몸을 낮춰
# 3~7 돌진을 유지한다. 앞 칸이 선 자세라 첫 40% 안에 홀드까지 가야 출발이 굼떠 보이지 않고,
# 후딜 되감기는 0(선 자세)에서 끝나 대기 시트와 그대로 이어진다.
const BLACKSMITH_DASH_SEQUENCE_START_FRAME := 0
const BLACKSMITH_DASH_HOLD_FRAME := 7
const BLACKSMITH_DASH_HOLD_START_PROGRESS := 0.4
# 호란 무기 오버레이(트윈스틱 조준): draw_primitive 정점/UV/색은 호출마다 새로 만들지 않는다.
static var _aim_overlay_points := PackedVector2Array([Vector2.ZERO, Vector2.ZERO, Vector2.ZERO, Vector2.ZERO])
static var _aim_overlay_uvs := PackedVector2Array([Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0)])
static var _aim_overlay_colors := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
# 활주 후딜 복귀(사용자 2026-09-20 "활주가 순식간에 지나가 어떤 모션인지 안 보인다"):
# 활주가 끝나는 순간 대기 자세로 튀지 않고, 후딜(dash_recovering) 진행의 앞 80% 동안
# 복귀 모션을 그린다. 전용 복귀 시트(player_dash_recover_*_texture, 한미량: 서핑 홀드 →
# 정면 서기 p2p)가 있으면 0→7 순재생, 없으면(세린) 활주 시트를 홀드 프레임→0 으로 되감는다.
# 두 경우 모두 마지막 프레임이 서 있는 앵커 포즈라 남은 20% 동안 그 프레임을 들고 있다가
# 대기 시트로 넘어가도 끊기지 않는다.
const DASH_RECOVERY_RETURN_END_PROGRESS := 0.8
const DASH_RECOVER_SHEET_FRAME_COUNT := 8
const WHEEL_SPIN_PREWARM_DEST_RECT := Rect2(Vector2(-4096.0, -4096.0), Vector2(1.0, 1.0))
const WHEEL_SPIN_PREWARM_TINT := Color(1.0, 1.0, 1.0, 0.01)
const DEFAULT_PLAYER_SILHOUETTE_RIM_INTENSITY := 0.65
const PLAYER_SILHOUETTE_RIM_OFFSET_PX := 2.0
# 신령환(호신령 빙의) 절차 폴백 팔레트. 곱셈 성분을 1.0 이하로만 잡아 blue를
# 깎는 난색 이동 — 구 시안 틴트(0.62,1.0,1.25)의 "해킹" 인상을 신열(神熱)로 교체.
const POSSESSION_FALLBACK_BODY_TINT := Color(1.00, 0.965, 0.86, 1.0)
const POSSESSION_FALLBACK_LIGHT_TINT := Color(1.00, 0.98, 0.90, 1.0)
const POSSESSION_FALLBACK_HALO := Color(0.900, 0.780, 0.440, 0.16)
const POSSESSION_FALLBACK_GRIP := Color(1.000, 0.965, 0.860, 0.55)

static var _character_rim_shader_ready: bool = false

var customization_overlay_renderer: Object = PlayerCustomizationOverlayRenderer.new()
var socket_glow_renderer: Object = PlayerSocketGlowRenderer.new()
var _wheel_spin_prewarmed_texture: Texture2D
var _silhouette_rim_material: ShaderMaterial
var _viper_wall_leap_body_heat_material: ShaderMaterial
# resolve-only 훅: 현재 컨텍스트가 그릴 base 스프라이트의 (texture, region, flip)을
# 그리지 않고 회수한다(듀얼 글리치 분신 글리치 슬라이스 디졸브용).
var _resolve_only := false
var _resolved_sprite: Dictionary = {}
var _last_drawn_sprite: Dictionary = {}


static func prewarm_assets() -> void:
	_prewarm_shared_assets()


func prewarm_runtime_assets() -> void:
	_prewarm_shared_assets()
	_get_viper_wall_leap_body_heat_material()


static func _prewarm_shared_assets() -> void:
	_character_rim_shader_ready = CharacterTopdownRimShader is Shader and ViperWallLeapBodyHeatShader is Shader


func clear_transient_canvas_items() -> void:
	_last_drawn_sprite.clear()


func get_last_drawn_sprite() -> Dictionary:
	return _last_drawn_sprite


static func _sample_msec(context: Dictionary) -> int:
	var sampled: Variant = context.get("player_sprite_sample_msec", null)
	return int(sampled) if sampled != null else Time.get_ticks_msec()


func resolve_current_sprite(
	context: Dictionary,
	player_visual_rect: Rect2,
	player_move_active: bool,
	player_pos: Vector2,
	paddle_size: Vector2,
	shake_offset: Vector2
) -> Dictionary:
	# draw()의 분기 로직을 그대로 타되, 단일 funnel(_draw_texture_region)에서
	# {texture, region, flip_h}만 기록하고 캔버스 그리기는 건너뛴다.
	_resolve_only = true
	_resolved_sprite = {}
	draw(null, context, player_visual_rect, player_move_active, player_pos, paddle_size, shake_offset)
	_resolve_only = false
	return _resolved_sprite


func draw(
	canvas: CanvasItem,
	context: Dictionary,
	player_visual_rect: Rect2,
	player_move_active: bool,
	player_pos: Vector2,
	paddle_size: Vector2,
	shake_offset: Vector2
) -> void:
	_prewarm_wheel_spin_sheet_draw(canvas, context)
	# §B-4: 탑다운 착석 라이더 시트가 체인 최상단이다 — 걷기/공격/대쉬 분기보다
	# 위에 둬야 안장 위에서 보행 프레임이 재생되지 않는다. 파츠·소켓 글로우 등
	# 후속 레이어 이관은 B 범위 밖(명시 이월)이라 여기서 그리지 않는다.
	if bool(context.get("player_mount_topdown_active", false)):
		var seated_payload: Dictionary = context.get("player_mount_rider_seated", {}) as Dictionary
		var seated_texture: Variant = seated_payload.get("texture", null)
		if seated_texture is Texture2D:
			var seated_texture_typed: Texture2D = seated_texture
			_draw_texture_region(
				canvas,
				seated_texture_typed,
				player_visual_rect,
				_get_mount_rider_seated_region(seated_texture_typed, seated_payload.get("spec", {}) as Dictionary),
				context
			)
			return

	if bool(context.get("player_victory_active", false)):
		var victory_texture = context.get("player_victory_sheet", null)
		if victory_texture is Texture2D:
			var victory_texture_typed: Texture2D = victory_texture
			_draw_texture_region(
				canvas,
				victory_texture_typed,
				player_visual_rect,
				_get_player_victory_sprite_region(context),
				context
			)
			return

	if bool(context.get("player_defeat_active", false)):
		var defeat_texture = context.get("player_defeat_sheet", null)
		if defeat_texture is Texture2D:
			var defeat_texture_typed: Texture2D = defeat_texture
			_draw_texture_region(
				canvas,
				defeat_texture_typed,
				player_visual_rect,
				_get_player_defeat_sprite_region(context),
				context
			)
			return

	# Venom Edge eye-slash strike: the viper sprite plays AT the boss's
	# position, NOT the player's, because she has appeared behind the boss
	# to slash. This is drawn before the boss (the boss layer renders after
	# the player layer in stage1_actor_renderer.draw), so the boss's body
	# automatically covers viper's lower torso/legs while her head, arms,
	# and X-cut slash effect remain visible above the boss. This is a
	# per-skill exception to the normal "draw at player_visual_rect" rule.
	if bool(context.get("viper_venom_edge_strike_active", false)) and bool(context.get("has_viper_venom_edge_strike_sheet", false)):
		var strike_texture = context.get("viper_venom_edge_strike_sheet", null)
		if strike_texture is Texture2D:
			var strike_texture_typed: Texture2D = strike_texture
			var boss_pos: Vector2 = Stage1ContextReader.as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
			var boss_paddle_size: Vector2 = Stage1ContextReader.as_vector2(context.get("boss_paddle_size", Vector2.ZERO), Vector2.ZERO)
			# Sprite ~2x boss paddle height so viper head + X-slash stay visible
			# above the boss, while viper legs sit behind the boss paddle.
			var strike_w: float = max(boss_paddle_size.x, 60.0)
			var strike_h: float = max(boss_paddle_size.y * 2.0, 80.0)
			var strike_rect := Rect2(
				boss_pos.x + boss_paddle_size.x * 0.5 - strike_w * 0.5 + shake_offset.x,
				boss_pos.y + boss_paddle_size.y - strike_h + shake_offset.y,
				strike_w,
				strike_h
			)
			_draw_texture_region(canvas, strike_texture_typed, strike_rect, _get_viper_venom_edge_strike_sprite_region(context), context)
			return

	# Venom Edge stationary (post-arrival, pre-strike) — viper holds Cell 1 of
	# the strike sheet at the boss's position, facing the camera. Same boss-
	# anchored rect math as the strike branch so the boss covers viper's
	# legs while her face stays visible above. Strike branch above takes
	# priority when both flags are active.
	if bool(context.get("viper_venom_edge_stationary_active", false)) and bool(context.get("has_viper_venom_edge_strike_sheet", false)):
		var stationary_texture = context.get("viper_venom_edge_strike_sheet", null)
		if stationary_texture is Texture2D:
			var stationary_texture_typed: Texture2D = stationary_texture
			var boss_pos: Vector2 = Stage1ContextReader.as_vector2(context.get("boss_pos", Vector2.ZERO), Vector2.ZERO)
			var boss_paddle_size: Vector2 = Stage1ContextReader.as_vector2(context.get("boss_paddle_size", Vector2.ZERO), Vector2.ZERO)
			var stationary_w: float = max(boss_paddle_size.x, 60.0)
			var stationary_h: float = max(boss_paddle_size.y * 2.0, 80.0)
			var stationary_rect := Rect2(
				boss_pos.x + boss_paddle_size.x * 0.5 - stationary_w * 0.5 + shake_offset.x,
				boss_pos.y + boss_paddle_size.y - stationary_h + shake_offset.y,
				stationary_w,
				stationary_h
			)
			_draw_texture_region(canvas, stationary_texture_typed, stationary_rect, _get_viper_venom_edge_stationary_sprite_region(context), context)
			return

	if bool(context.get("status_player_stun_active", false)) and bool(context.get("has_viper_stun_sheet", false)):
		var stun_texture = context.get("viper_stun_sheet", null)
		if stun_texture is Texture2D:
			var stun_texture_typed: Texture2D = stun_texture
			_draw_texture_region(canvas, stun_texture_typed, player_visual_rect, _get_viper_stun_sprite_region(context), context)
			return

	if bool(context.get("status_player_confusion_active", false)) and bool(context.get("has_viper_confusion_sheet", false)):
		var confusion_texture = context.get("viper_confusion_sheet", null)
		if confusion_texture is Texture2D:
			var confusion_texture_typed: Texture2D = confusion_texture
			_draw_texture_region(canvas, confusion_texture_typed, player_visual_rect, _get_viper_confusion_sprite_region(context), context)
			return

	if bool(context.get("player_wheel_spin_active", false)):
		var wheel_spin_texture = context.get("player_wheel_spin_sheet", null)
		if wheel_spin_texture is Texture2D:
			var wheel_spin_texture_typed: Texture2D = wheel_spin_texture
			_draw_texture_region(
				canvas,
				wheel_spin_texture_typed,
				player_visual_rect,
				_get_player_wheel_spin_sprite_region(context),
				context
			)
			return

	if bool(context.get("viper_tumble_active", false)) and bool(context.get("has_viper_tumble_sheet", false)):
		var tumble_texture = context.get("viper_tumble_sheet", null)
		if tumble_texture is Texture2D:
			var tumble_texture_typed: Texture2D = tumble_texture
			_draw_texture_region(canvas, tumble_texture_typed, player_visual_rect, _get_viper_tumble_sprite_region(context), context)
			return

	if bool(context.get("viper_blade_fire_active", false)) and bool(context.get("has_viper_blade_fire_sheet", false)):
		var blade_fire_texture = context.get("viper_blade_fire_sheet", null)
		if blade_fire_texture is Texture2D:
			var blade_fire_texture_typed: Texture2D = blade_fire_texture
			_draw_texture_region(canvas, blade_fire_texture_typed, player_visual_rect, _get_viper_blade_fire_sprite_region(context), context)
			return

	var viper_throw_active: bool = bool(context.get("viper_chaos_throw_active", false)) or bool(context.get("active_item_throw_windup_active", false))
	if viper_throw_active and bool(context.get("has_viper_throw_sheet", false)):
		var throw_texture = context.get("viper_throw_sheet", null)
		if throw_texture is Texture2D:
			var throw_texture_typed: Texture2D = throw_texture
			_draw_texture_region(canvas, throw_texture_typed, player_visual_rect, _get_viper_throw_sprite_region(context), context)
			return

	# Hover sheet plays for the full airborne window (jetpack thrust active OR
	# still above the floor while falling), so the visual stays in the hover
	# pose during gravity descent and direction changes instead of snapping
	# to standing/walking the moment thrust stops. Yields to:
	#   - player_hit_active: attack / up-kick branches own ball-contact poses
	#   - marshal/core_flip kick phases (wall_flight / wall_cling / flying_kick):
	#     those skill states have their own dedicated sheets below; hover would
	#     otherwise intercept whenever the kick begins from an airborne state
	#     because viper_jetpack_airborne stays true while offset_y is non-zero
	var hover_yields_to_kick: bool = (
		bool(context.get("viper_marshal_wall_flight_active", false))
		or bool(context.get("viper_marshal_wall_cling_active", false))
		or bool(context.get("viper_flying_kick_active", false))
	)
	if (
		bool(context.get("viper_jetpack_airborne", false))
		and not bool(context.get("player_hit_active", false))
		and not hover_yields_to_kick
		and bool(context.get("has_viper_hover_sheet", false))
		and not ViperAirborneRenderToggles.is_hover_sheet_draw_disabled()
	):
		var hover_texture = _get_viper_hover_texture(context)
		if hover_texture is Texture2D:
			var hover_texture_typed: Texture2D = hover_texture
			_draw_texture_region(canvas, hover_texture_typed, player_visual_rect, _get_viper_hover_sprite_region(context), context)
			return

	if bool(context.get("viper_flying_kick_active", false)) and bool(context.get("has_viper_flying_kick_sheet", false)):
		var flying_kick_texture = _get_viper_flying_kick_texture(context)
		if flying_kick_texture is Texture2D:
			var flying_kick_texture_typed: Texture2D = flying_kick_texture
			_draw_texture_region(canvas, flying_kick_texture_typed, player_visual_rect, _get_viper_flying_kick_sprite_region(context), context)
			return

	if bool(context.get("viper_marshal_wall_flight_active", false)) and bool(context.get("has_viper_wall_flight_sheet", false)):
		var wall_flight_texture = _get_viper_wall_flight_texture(context)
		if wall_flight_texture is Texture2D:
			var wall_flight_texture_typed: Texture2D = wall_flight_texture
			_draw_texture_region(canvas, wall_flight_texture_typed, player_visual_rect, _get_viper_wall_flight_sprite_region(context), context)
			return

	if bool(context.get("viper_marshal_wall_cling_active", false)) and bool(context.get("has_viper_wall_cling_sheet", false)):
		var wall_cling_texture = _get_viper_wall_cling_texture(context)
		if wall_cling_texture is Texture2D:
			var wall_cling_texture_typed: Texture2D = wall_cling_texture
			_draw_texture_region(canvas, wall_cling_texture_typed, player_visual_rect, _get_viper_wall_cling_sprite_region(context), context)
			return

	# Commando weapon firing / placement / control animations. These authored
	# sheets replace the failed weapon overlay approach: the weapon, grip hands,
	# arms, and body pose are drawn together for the trigger window only.
	if bool(context.get("commando_weapon_fire_active", false)):
		var weapon_fire_texture = context.get("commando_weapon_fire_sheet", null)
		if weapon_fire_texture is Texture2D:
			var weapon_fire_texture_typed: Texture2D = weapon_fire_texture
			_draw_texture_region(
				canvas,
				weapon_fire_texture_typed,
				player_visual_rect,
				_get_commando_weapon_fire_sprite_region(context, weapon_fire_texture_typed),
				context,
				bool(context.get("commando_weapon_fire_flip_h", false))
			)
			return

	# Commando pistol-fire animation overrides the ball-contact / idle / walk
	# branches while the windup or post-shot timers are running. The cell layout
	# is locked to the 4x2 grid produced by the Gemini pistol-fire sheet, and
	# the cell index comes from `battle_draw_actor_context.gd` so the muzzle
	# flash frame stays aligned with `_play_fire_audio()` (gunshot.wav).
	if bool(context.get("commando_pistol_fire_active", false)):
		var pistol_fire_texture = context.get("commando_pistol_fire_sheet", null)
		if pistol_fire_texture is Texture2D:
			var pistol_fire_texture_typed: Texture2D = pistol_fire_texture
			_draw_texture_region(
				canvas,
				pistol_fire_texture_typed,
				player_visual_rect,
				_get_commando_pistol_fire_sprite_region(context, pistol_fire_texture_typed),
				context,
				bool(context.get("commando_pistol_fire_flip_h", false))
			)
			return

	# Commando radio-call animation shared by supply drop, emergency supply,
	# and fire-support call windows. It yields to actual weapon fire / pistol
	# fire, then overrides attack / idle / walk while the call is active.
	if bool(context.get("commando_radio_call_active", false)):
		var radio_call_texture = context.get("commando_radio_call_sheet", null)
		if radio_call_texture is Texture2D:
			var radio_call_texture_typed: Texture2D = radio_call_texture
			_draw_texture_region(
				canvas,
				radio_call_texture_typed,
				player_visual_rect,
				_get_commando_radio_call_sprite_region(context),
				context
			)
			return

	# Commando ball-strike attack: muay-thai clothesline-style squat-uppercut.
	# Triggered while `player_hit_active` is running; commando_attack_active is
	# already gated against the pistol-fire branch in actor context so they
	# never compete. Frame index reuses `player_hit_frame` since the actor
	# context advertises `player_hit_frame_count = 8` for commando.
	if bool(context.get("commando_attack_active", false)):
		var commando_attack_texture = context.get("commando_attack_sheet", null)
		if commando_attack_texture is Texture2D:
			var commando_attack_texture_typed: Texture2D = commando_attack_texture
			_draw_texture_region(
				canvas,
				commando_attack_texture_typed,
				player_visual_rect,
				_get_commando_attack_sprite_region(context),
				context,
				bool(context.get("commando_attack_flip_h", false))
			)
			return

	# 벼리 Thor Shield raise / guard / fold. Original parity: while the shield is
	# up the umbrella pose owns the body ahead of any paddle-hit swing, so a hit
	# animation still finishing when ↑ is pressed cannot flash the attack sheet
	# over the rising shield.
	if bool(context.get("blacksmith_thor_shield_deploy_active", false)):
		# 벼리 가드 걷기(2026-10-04): 가드가 다 선 채 움직이면 방패를 머리 위에 받친 게걸음
		# 시트(방향별 4x2 8칸)를 그린다. 칸은 일반 걷기와 같은 거리계(player_sprite_frame)라
		# 25% 속도에서 칸당 약 0.2초로 넘어가고, 벽에 막혀 못 가면 멈춘다(GRT-012). 멈추면 아래
		# 들기 시트 15칸(가드 정지)이다. 덧그림은 들기 칸 번호와 섞이지 않게 별도 동작 id 로 그린다.
		if player_move_active and bool(context.get("blacksmith_guard_walk_ready", false)):
			var guard_walk_texture = context.get(
				"blacksmith_guard_walk_left_sheet" if int(context.get("player_walk_direction", 1)) < 0 else "blacksmith_guard_walk_right_sheet",
				null
			)
			if guard_walk_texture is Texture2D:
				var guard_walk_texture_typed: Texture2D = guard_walk_texture
				var guard_walk_cols: int = int(context.get("blacksmith_guard_walk_grid_cols", 4))
				var guard_walk_frame_count: int = maxi(1, int(context.get("blacksmith_guard_walk_frame_count", 8)))
				var guard_walk_frame: int = posmod(int(context.get("player_sprite_frame", 0)), guard_walk_frame_count)
				var guard_walk_cell_w: float = float(context.get("blacksmith_guard_walk_cell_width", 160.0))
				var guard_walk_cell_h: float = float(context.get("blacksmith_guard_walk_cell_height", 160.0))
				_draw_texture_with_customization_overlays(
					canvas,
					guard_walk_texture_typed,
					player_visual_rect,
					_get_cell_region(guard_walk_frame, guard_walk_cols, guard_walk_cell_w, guard_walk_cell_h),
					context,
					"thor_shield_walk",
					guard_walk_frame,
					_get_walk_direction(context),
					{
						"grid_cols": guard_walk_cols,
						"grid_rows": 2,
						"frame_count": guard_walk_frame_count,
						"cell_width": guard_walk_cell_w,
						"cell_height": guard_walk_cell_h,
					},
					true
				)
				return
		var thor_shield_texture = context.get("blacksmith_thor_shield_deploy_sheet", null)
		if thor_shield_texture is Texture2D:
			var thor_shield_texture_typed: Texture2D = thor_shield_texture
			_draw_texture_with_customization_overlays(
				canvas,
				thor_shield_texture_typed,
				player_visual_rect,
				_get_blacksmith_thor_shield_deploy_sprite_region(context),
				context,
				"thor_shield",
				int(context.get("blacksmith_thor_shield_deploy_frame", 0)),
				"back",
				{
					"grid_cols": int(context.get("blacksmith_thor_shield_deploy_grid_cols", 4)),
					"grid_rows": int(context.get("blacksmith_thor_shield_deploy_grid_rows", 4)),
					"frame_count": int(context.get("blacksmith_thor_shield_deploy_frame_count", 16)),
					"cell_width": float(context.get("blacksmith_thor_shield_deploy_cell_width", 160.0)),
					"cell_height": float(context.get("blacksmith_thor_shield_deploy_cell_height", 160.0)),
				},
				true
			)
			return

	# 벼리 스턴(2026-10-04): 문맥 빌더의 blacksmith_stun_sheet_active 하나로 고른다. 토르 실드를
	# 펼친 동안은 위 가드 분기가 먼저 이긴다.
	if bool(context.get("blacksmith_stun_sheet_active", false)):
		var blacksmith_stun_texture = context.get("blacksmith_stun_sheet", null)
		if blacksmith_stun_texture is Texture2D:
			var blacksmith_stun_texture_typed: Texture2D = blacksmith_stun_texture
			_draw_texture_region(canvas, blacksmith_stun_texture_typed, player_visual_rect, _get_blacksmith_stun_sprite_region(context), context)
			return

	# 벼리 화차 망치질(2026-10-06): 청사진 곁에서 ↓를 누르고 있는 동안 공격 시트(4x4)의 들기·내려치기 칸을
	# 망치 위상으로 돌며 청사진 쪽을 본다(원본은 발토르 망치를 따로 그렸다).
	if bool(context.get("blacksmith_turret_hammer_active", false)):
		var hammer_side: int = int(context.get("blacksmith_turret_hammer_side", 1))
		var hammer_texture = context.get("player_attack_left_sheet" if hammer_side < 0 else "player_attack_right_sheet", null)
		if hammer_texture is Texture2D:
			var hammer_texture_typed: Texture2D = hammer_texture
			var hammer_cols: int = maxi(1, int(context.get("player_directional_attack_grid_cols", PLAYER_DIRECTIONAL_ATTACK_GRID_COLS)))
			var hammer_rows: int = maxi(1, int(context.get("player_directional_attack_grid_rows", PLAYER_DIRECTIONAL_ATTACK_GRID_ROWS)))
			var hammer_frame: int = clampi(int(context.get("blacksmith_turret_hammer_frame", 0)), 0, hammer_cols * hammer_rows - 1)
			var hammer_cell_w: float = float(context.get("player_directional_attack_cell_width", 160.0))
			var hammer_cell_h: float = float(context.get("player_directional_attack_cell_height", 160.0))
			_draw_texture_with_customization_overlays(
				canvas,
				hammer_texture_typed,
				player_visual_rect,
				_get_cell_region(hammer_frame, hammer_cols, hammer_cell_w, hammer_cell_h),
				context,
				"attack",
				hammer_frame,
				"left" if hammer_side < 0 else "right",
				{
					"grid_cols": hammer_cols,
					"grid_rows": hammer_rows,
					"frame_count": hammer_cols * hammer_rows,
					"cell_width": hammer_cell_w,
					"cell_height": hammer_cell_h,
				}
			)
			return

	if bool(context.get("player_hit_active", false)) and bool(context.get("player_hit_center", false)) and bool(context.get("has_viper_up_kick_sheet", false)):
		var up_kick_texture = _get_viper_up_kick_texture(context)
		if up_kick_texture is Texture2D:
			var up_kick_texture_typed: Texture2D = up_kick_texture
			_draw_texture_region(canvas, up_kick_texture_typed, player_visual_rect, _get_viper_up_kick_sprite_region(context), context)
			return

	if bool(context.get("player_hit_active", false)):
		var directional_attack_texture = _get_player_directional_attack_texture(context)
		if directional_attack_texture is Texture2D:
			var directional_attack_texture_typed: Texture2D = directional_attack_texture
			_draw_texture_with_customization_overlays(
				canvas,
				directional_attack_texture_typed,
				player_visual_rect,
				_get_player_directional_attack_sprite_region(context),
				context,
				"attack",
				int(context.get("player_hit_frame", 0)),
				_get_hit_direction(context),
				{
					"grid_cols": int(context.get("player_directional_attack_grid_cols", PLAYER_DIRECTIONAL_ATTACK_GRID_COLS)),
					"grid_rows": int(context.get("player_directional_attack_grid_rows", PLAYER_DIRECTIONAL_ATTACK_GRID_ROWS)),
					"frame_count": int(context.get("player_hit_frame_count", PLAYER_DIRECTIONAL_ATTACK_GRID_COLS * PLAYER_DIRECTIONAL_ATTACK_GRID_ROWS)),
					"cell_width": float(context.get("player_directional_attack_cell_width", 160.0)),
					"cell_height": float(context.get("player_directional_attack_cell_height", 160.0)),
				}
			)
			return

		# Legacy Smasher attack sheet: 4x2 grid, 8 frames, cell 344x384.
		var attack_texture = context.get("player_attack_sheet", null)
		if attack_texture is Texture2D:
			var attack_texture_typed: Texture2D = attack_texture
			_draw_texture_with_customization_overlays(
				canvas,
				attack_texture_typed,
				player_visual_rect,
				_get_player_attack_sprite_region(context),
				context,
				"attack",
				int(context.get("player_hit_frame", 0)),
				_get_hit_direction(context),
				{
					"grid_cols": PLAYER_ATTACK_GRID_COLS,
					"grid_rows": PLAYER_ATTACK_GRID_ROWS,
					"frame_count": PLAYER_ATTACK_GRID_COLS * PLAYER_ATTACK_GRID_ROWS,
					"cell_width": float(context.get("player_attack_cell_width", 344.0)),
					"cell_height": float(context.get("player_attack_cell_height", 384.0)),
				}
			)
			return
		var hit_texture = context.get("player_hit_left_strip_texture", null) if int(context.get("player_hit_side", 1)) < 0 else context.get("player_hit_right_strip_texture", null)
		if hit_texture is Texture2D:
			var hit_strip_texture: Texture2D = hit_texture
			_draw_texture_region(canvas, hit_strip_texture, player_visual_rect, _get_player_hit_sprite_region(context), context)
			return
		var hit_pose_texture = context.get("player_hit_sprite_texture", null)
		if hit_pose_texture is Texture2D:
			var hit_pose_texture_typed: Texture2D = hit_pose_texture
			_draw_texture_region(canvas, hit_pose_texture_typed, player_visual_rect, Rect2(Vector2.ZERO, hit_pose_texture_typed.get_size()), context)
			return

	# 활주 후딜 복귀: 후딜 동안은 입력이 막혀 speed 0(= move 비활성)이므로 대기 분기보다
	# 먼저 잡아 활주 시트를 되감는다. 연쇄 활주로 dash_active 가 다시 서면 아래 활주 분기가 이긴다.
	if not player_move_active and _is_dash_recovery_return_active(context):
		var uses_recover_sheet: bool = _get_player_dash_recover_texture(context) is Texture2D
		var recovery_dash_texture = _get_player_dash_recover_texture(context) if uses_recover_sheet else _get_player_directional_dash_texture(context)
		if recovery_dash_texture is Texture2D:
			var recovery_dash_texture_typed: Texture2D = recovery_dash_texture
			var recovery_dash_frame: int = _get_player_dash_recovery_frame(context)
			_draw_texture_with_customization_overlays(
				canvas,
				recovery_dash_texture_typed,
				player_visual_rect,
				_get_player_directional_dash_region(context, recovery_dash_frame),
				context,
				"dash_recover" if uses_recover_sheet else "dash",
				recovery_dash_frame,
				_get_walk_direction(context),
				{
					"grid_cols": int(context.get("player_directional_dash_grid_cols", DEFAULT_PLAYER_DIRECTIONAL_DASH_GRID_COLS)),
					"grid_rows": 2,
					"frame_count": int(context.get("player_directional_dash_frame_count", DEFAULT_PLAYER_DIRECTIONAL_DASH_FRAME_COUNT)),
					"cell_width": float(context.get("player_directional_dash_cell_width", 160.0)),
					"cell_height": float(context.get("player_directional_dash_cell_height", 160.0)),
				},
				true
			)
			return

	# 호란 트윈스틱 조준(2026-09-22): 대기/걷기 대신 조준 띠 시트(빈 그립) + 무기 오버레이를
	# 그린다. 활주(dash_active)·활주 복귀·타격·화기 시트가 이기는 프레임은 위 분기들이 먼저 잡는다.
	if bool(context.get("commando_aim_active", false)) and not bool(context.get("dash_active", false)):
		var aim_sheet = context.get("commando_aim_sheet", null)
		if aim_sheet is Texture2D:
			var aim_sheet_typed: Texture2D = aim_sheet
			var aim_frame: int = int(context.get("commando_aim_frame", 0))
			# 가운데 띠: 양손이 몸통 뒤에 숨는 정면 조준이라 무기를 몸 뒤에 먼저 그려 총열만 어깨 위로 보인다.
			var overlay_behind: bool = bool(context.get("commando_aim_overlay_behind", false))
			if overlay_behind:
				_draw_commando_aim_overlay(canvas, context, player_visual_rect)
			_draw_texture_with_customization_overlays(
				canvas,
				aim_sheet_typed,
				player_visual_rect,
				_get_cell_region(aim_frame, 4, 160.0, 160.0),
				context,
				"aim",
				aim_frame,
				_get_walk_direction(context) if player_move_active else "back",
				{
					"grid_cols": 4,
					"grid_rows": 2,
					"frame_count": 8,
					"cell_width": 160.0,
					"cell_height": 160.0,
				},
				true
			)
			if not overlay_behind:
				_draw_commando_aim_overlay(canvas, context, player_visual_rect)
			return

	var idle_texture = context.get("player_idle_sprite_texture", null)
	if not player_move_active and idle_texture is Texture2D:
		var idle_texture_typed: Texture2D = idle_texture
		_draw_texture_with_customization_overlays(
			canvas,
			idle_texture_typed,
			player_visual_rect,
			_get_player_idle_sprite_region(context),
			context,
			"idle",
			int(context.get("player_idle_frame", 0)),
			"back",
			{
				"grid_cols": int(context.get("player_idle_grid_cols", 1)),
				"grid_rows": int(context.get("player_idle_grid_rows", 1)),
				"frame_count": int(context.get("player_idle_frame_count", 1)),
				"cell_width": float(context.get("player_idle_cell_width", 160.0)),
				"cell_height": float(context.get("player_idle_cell_height", 160.0)),
			},
			true
		)
		return

	if player_move_active:
		if bool(context.get("dash_active", false)) and bool(context.get("has_player_directional_dash_sheet", false)):
			var directional_dash_texture = _get_player_directional_dash_texture(context)
			if directional_dash_texture is Texture2D:
				var directional_dash_texture_typed: Texture2D = directional_dash_texture
				var directional_dash_frame: int = _get_player_directional_dash_frame(context)
				_draw_texture_with_customization_overlays(
					canvas,
					directional_dash_texture_typed,
					player_visual_rect,
					_get_player_directional_dash_region(context, directional_dash_frame),
					context,
					"dash",
					directional_dash_frame,
					_get_walk_direction(context),
					{
						"grid_cols": int(context.get("player_directional_dash_grid_cols", DEFAULT_PLAYER_DIRECTIONAL_DASH_GRID_COLS)),
						"grid_rows": 2,
						"frame_count": int(context.get("player_directional_dash_frame_count", DEFAULT_PLAYER_DIRECTIONAL_DASH_FRAME_COUNT)),
						"cell_width": float(context.get("player_directional_dash_cell_width", 160.0)),
						"cell_height": float(context.get("player_directional_dash_cell_height", 160.0)),
					},
					true
				)
				return

		var directional_walk_texture = _get_player_directional_walk_texture(context)
		if directional_walk_texture is Texture2D:
			var directional_walk_texture_typed: Texture2D = directional_walk_texture
			_draw_texture_with_customization_overlays(
				canvas,
				directional_walk_texture_typed,
				player_visual_rect,
				_get_player_directional_walk_region(context),
				context,
				_get_move_motion_id(context),
				int(context.get("player_sprite_frame", 0)),
				_get_walk_direction(context),
				{
					"grid_cols": int(context.get("player_directional_walk_grid_cols", DEFAULT_PLAYER_DIRECTIONAL_WALK_GRID_COLS)),
					"grid_rows": 2,
					"frame_count": int(context.get("player_directional_walk_frame_count", DEFAULT_PLAYER_DIRECTIONAL_WALK_FRAME_COUNT)),
					"cell_width": float(context.get("player_directional_walk_cell_width", 160.0)),
					"cell_height": float(context.get("player_directional_walk_cell_height", 160.0)),
				},
				true
			)
			return

	var sprite_texture = context.get("player_sprite_texture", null)
	if sprite_texture is Texture2D:
		var walk_texture_typed: Texture2D = sprite_texture
		_draw_texture_with_customization_overlays(
			canvas,
			walk_texture_typed,
			player_visual_rect,
			_get_player_sprite_region(context),
			context,
			_get_move_motion_id(context),
			int(context.get("player_sprite_frame", 0)),
			_get_walk_direction(context),
			{
				"grid_cols": max(1, int(context.get("player_sprite_frame_count", 6))),
				"grid_rows": 1,
				"frame_count": max(1, int(context.get("player_sprite_frame_count", 6))),
				"cell_width": float(context.get("player_sprite_frame_width", 250.0)),
				"cell_height": float(context.get("player_sprite_frame_height", 120.0)),
			},
			true
		)
		return

	draw_fallback(canvas, context, player_pos, paddle_size, shake_offset)


func _get_player_victory_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("player_victory_cell_width", 160.0))
	var cell_h: float = float(context.get("player_victory_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("player_victory_grid_cols", 4)))
	var max_frame: int = max(0, int(context.get("player_victory_frame_count", 16)) - 1)
	var frame: int = clamp(int(context.get("player_victory_frame", 0)), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_player_defeat_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("player_defeat_cell_width", 160.0))
	var cell_h: float = float(context.get("player_defeat_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("player_defeat_grid_cols", 4)))
	var max_frame: int = max(0, int(context.get("player_defeat_frame_count", 16)) - 1)
	var frame: int = clamp(int(context.get("player_defeat_frame", 0)), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_player_wheel_spin_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("player_wheel_spin_cell_width", 160.0))
	var cell_h: float = float(context.get("player_wheel_spin_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("player_wheel_spin_grid_cols", 4)))
	var max_frame: int = max(0, int(context.get("player_wheel_spin_frame_count", 16)) - 1)
	var frame: int = clamp(int(context.get("player_wheel_spin_frame", 0)), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _prewarm_wheel_spin_sheet_draw(canvas: CanvasItem, context: Dictionary) -> void:
	if canvas == null:
		return
	var wheel_spin_texture = context.get("player_wheel_spin_sheet", null)
	if not (wheel_spin_texture is Texture2D):
		return
	var wheel_spin_texture_typed: Texture2D = wheel_spin_texture
	if _wheel_spin_prewarmed_texture == wheel_spin_texture_typed:
		return
	canvas.draw_texture_rect_region(
		wheel_spin_texture_typed,
		WHEEL_SPIN_PREWARM_DEST_RECT,
		_get_player_wheel_spin_prewarm_source_rect(context),
		WHEEL_SPIN_PREWARM_TINT,
		false,
		true
	)
	_wheel_spin_prewarmed_texture = wheel_spin_texture_typed


func _get_player_wheel_spin_prewarm_source_rect(context: Dictionary) -> Rect2:
	return _get_player_wheel_spin_sprite_region(context)


# 착석 라이더 셀 rect. 그리드는 **N 카탈로그 spec** 이 정본이고(이미지 크기에서
# 추론 금지 — atlas grid authority), 착석은 정지 포즈라 frame 0 을 쓴다.
static func _get_mount_rider_seated_region(texture: Texture2D, spec: Dictionary) -> Rect2:
	if texture == null:
		return Rect2()
	var cols: int = maxi(1, int(spec.get("cols", 1)))
	var rows: int = maxi(1, int(spec.get("rows", 1)))
	return Rect2(
		Vector2.ZERO,
		Vector2(float(texture.get_width()) / float(cols), float(texture.get_height()) / float(rows))
	)


func draw_fallback(
	canvas: CanvasItem,
	context: Dictionary,
	player_pos: Vector2,
	paddle_size: Vector2,
	shake_offset: Vector2
) -> void:
	if _resolve_only:
		return
	var player_color: Color = _as_color(context.get("player_color", Color(0.25, 0.45, 1.0)), Color(0.25, 0.45, 1.0))
	var player_color_light: Color = _as_color(context.get("player_color_light", Color(0.40, 0.60, 1.0)), Color(0.40, 0.60, 1.0))
	if bool(context.get("dash_recovering", false)):
		var stun_tint: Color = _get_dash_recovery_modulate()
		player_color = _multiply_rgb(player_color, stun_tint)
		player_color_light = _multiply_rgb(player_color_light, stun_tint)
	if bool(context.get("active_item_aipill_active", false)):
		# 신령환 빙의: 시안 "해킹" 틴트가 아니라 신열(神熱) 난색 이동.
		# blue만 깎아 안에서 타오르는 인상을 만든다(§신령환 빙의 팔레트).
		player_color = _multiply_rgb(player_color, POSSESSION_FALLBACK_BODY_TINT)
		player_color_light = _multiply_rgb(player_color_light, POSSESSION_FALLBACK_LIGHT_TINT)
	var explicit_modulate: Color = _as_color(context.get("player_sprite_modulate", Color.WHITE), Color.WHITE)
	player_color = _multiply_rgb(player_color, explicit_modulate)
	player_color_light = _multiply_rgb(player_color_light, explicit_modulate)
	if _is_optimus_context(context):
		_draw_optimus_placeholder(
			canvas,
			context,
			player_pos,
			paddle_size,
			shake_offset,
			player_color,
			player_color_light
		)
		if bool(context.get("active_item_aipill_active", false)):
			_draw_possession_paddle_fallback(canvas, player_pos, paddle_size, shake_offset)
		return
	canvas.draw_rect(Rect2(player_pos + shake_offset, paddle_size), player_color)
	canvas.draw_rect(
		Rect2(player_pos.x + 2.0 + shake_offset.x, player_pos.y + 2.0 + shake_offset.y, paddle_size.x - 4.0, paddle_size.y / 3.0),
		player_color_light
	)
	if bool(context.get("active_item_aipill_active", false)):
		_draw_possession_paddle_fallback(canvas, player_pos, paddle_size, shake_offset)


func _is_optimus_context(context: Dictionary) -> bool:
	return str(context.get("selected_character_type", "")).strip_edges().to_lower() == "optimus"


func _draw_optimus_placeholder(
	canvas: CanvasItem,
	context: Dictionary,
	player_pos: Vector2,
	paddle_size: Vector2,
	shake_offset: Vector2,
	player_color: Color,
	player_color_light: Color
) -> void:
	var origin := player_pos + shake_offset
	var energy_ratio: float = clampf(float(context.get("player_energy_ratio", context.get("optimus_energy_ratio", 1.0))), 0.0, 1.0)
	var body_rect := Rect2(origin, paddle_size)
	var body_alpha: float = 0.36 + energy_ratio * 0.22
	canvas.draw_rect(body_rect, Color(player_color.r, player_color.g, player_color.b, body_alpha))

	var inset_x: float = min(12.0, paddle_size.x * 0.12)
	var inset_y: float = min(10.0, paddle_size.y * 0.16)
	var inner_rect := Rect2(
		origin + Vector2(inset_x, inset_y),
		Vector2(max(1.0, paddle_size.x - inset_x * 2.0), max(1.0, paddle_size.y - inset_y * 2.0))
	)
	canvas.draw_rect(inner_rect, Color(player_color_light.r, player_color_light.g, player_color_light.b, 0.26 + energy_ratio * 0.24), false, 2.0)

	var center := body_rect.get_center()
	var core_radius: float = clampf(min(paddle_size.x, paddle_size.y) * 0.16, 7.0, 24.0)
	canvas.draw_circle(center, core_radius * 1.65, Color(0.35, 0.95, 1.0, 0.10 + energy_ratio * 0.18))
	canvas.draw_circle(center, core_radius, Color(player_color_light.r, player_color_light.g, player_color_light.b, 0.58 + energy_ratio * 0.28))
	canvas.draw_circle(center, core_radius * 0.45, Color(1.0, 1.0, 1.0, 0.55 + energy_ratio * 0.35))

	var rail_height: float = clampf(paddle_size.y * 0.12, 4.0, 14.0)
	canvas.draw_rect(
		Rect2(origin.x + inset_x, origin.y + inset_y, inner_rect.size.x, rail_height),
		Color(1.0, 1.0, 1.0, 0.20 + energy_ratio * 0.18)
	)
	canvas.draw_rect(
		Rect2(origin.x + inset_x, origin.y + paddle_size.y - inset_y - rail_height, inner_rect.size.x, rail_height),
		Color(0.05, 0.22, 0.35, 0.28)
	)

	var pod_width: float = clampf(paddle_size.x * 0.08, 4.0, 14.0)
	var pod_height: float = max(6.0, paddle_size.y * 0.52)
	var pod_y: float = center.y - pod_height * 0.5
	canvas.draw_rect(
		Rect2(origin.x + inset_x * 0.35, pod_y, pod_width, pod_height),
		Color(player_color_light.r, player_color_light.g, player_color_light.b, 0.34 + energy_ratio * 0.22)
	)
	canvas.draw_rect(
		Rect2(origin.x + paddle_size.x - inset_x * 0.35 - pod_width, pod_y, pod_width, pod_height),
		Color(player_color_light.r, player_color_light.g, player_color_light.b, 0.34 + energy_ratio * 0.22)
	)


func _get_player_idle_sprite_region(context: Dictionary) -> Rect2:
	var grid_cols: int = int(context.get("player_idle_grid_cols", 1))
	var grid_rows: int = int(context.get("player_idle_grid_rows", 1))
	if grid_cols > 1 and grid_rows > 1:
		var cell_w: float = float(context.get("player_idle_cell_width", 160.0))
		var cell_h: float = float(context.get("player_idle_cell_height", 160.0))
		var max_frame: int = max(0, grid_cols * grid_rows - 1)
		var frame: int = clamp(int(context.get("player_idle_frame", 0)), 0, max_frame)
		var col: int = frame % grid_cols
		@warning_ignore("integer_division")
		var row: int = int(frame / grid_cols)
		return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)
	var frame_x: float = float(context.get("player_sprite_frame_width", 250.0)) * float(context.get("player_idle_frame", 0))
	return Rect2(frame_x, 0.0, float(context.get("player_sprite_frame_width", 250.0)), float(context.get("player_sprite_frame_height", 120.0)))


func _get_player_hit_sprite_region(context: Dictionary) -> Rect2:
	var frame_x: float = float(context.get("player_hit_frame_width", 250.0)) * float(context.get("player_hit_frame", 0))
	return Rect2(frame_x, 0.0, float(context.get("player_hit_frame_width", 250.0)), float(context.get("player_hit_frame_height", 120.0)))


func _get_blacksmith_thor_shield_deploy_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("blacksmith_thor_shield_deploy_cell_width", 160.0))
	var cell_h: float = float(context.get("blacksmith_thor_shield_deploy_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("blacksmith_thor_shield_deploy_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("blacksmith_thor_shield_deploy_frame_count", 16)))
	var frame: int = clamp(int(context.get("blacksmith_thor_shield_deploy_frame", 0)), 0, frame_count - 1)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


# Directional Smasher attack sheets: 4x4 grids, 16 frames total, default
# cell 160x160. Maps `player_hit_frame` (0..15) onto the same row-major
# layout used by the generated PNGs.
const PLAYER_DIRECTIONAL_ATTACK_GRID_COLS := 4
const PLAYER_DIRECTIONAL_ATTACK_GRID_ROWS := 4


func _get_viper_up_kick_texture(context: Dictionary) -> Variant:
	var side: int = int(context.get("player_hit_side", context.get("player_walk_direction", 1)))
	var primary_key := "viper_up_kick_left_sheet" if side < 0 else "viper_up_kick_right_sheet"
	var fallback_key := "viper_up_kick_right_sheet" if side < 0 else "viper_up_kick_left_sheet"
	var texture = context.get(primary_key, null)
	if texture is Texture2D:
		return texture
	return context.get(fallback_key, null)


func _get_viper_up_kick_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_up_kick_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_up_kick_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_up_kick_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("viper_up_kick_frame_count", 8)))
	var hit_frame: int = int(context.get("player_hit_frame", 0))
	var frame: int = clamp(hit_frame, 0, frame_count - 1)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_viper_hover_texture(context: Dictionary) -> Variant:
	var direction: int = int(context.get("player_walk_direction", 1))
	var primary_key := "viper_hover_left_sheet" if direction < 0 else "viper_hover_right_sheet"
	var fallback_key := "viper_hover_right_sheet" if direction < 0 else "viper_hover_left_sheet"
	var texture = context.get(primary_key, null)
	if texture is Texture2D:
		return texture
	return context.get(fallback_key, null)


func _get_viper_hover_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_hover_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_hover_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_hover_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("viper_hover_frame_count", 8)))
	var time_ms: int = _sample_msec(context)
	@warning_ignore("integer_division")
	var frame: int = (time_ms / 100) % frame_count
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


# Stun sheet: 8 looping frames, 80ms/cell (640ms full cycle) — fast crackle
# matches the electricity-flicker read used by Dalji boss stun.
func _get_viper_stun_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_stun_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_stun_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_stun_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("viper_stun_frame_count", 8)))
	var time_ms: int = _sample_msec(context)
	@warning_ignore("integer_division")
	var frame: int = (time_ms / 80) % frame_count
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


# 벼리 스턴 시트: 8칸 80ms 반복(세린 스턴과 같은 640ms 주기, 후보 미리보기 간격 그대로).
func _get_blacksmith_stun_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("blacksmith_stun_cell_width", 160.0))
	var cell_h: float = float(context.get("blacksmith_stun_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("blacksmith_stun_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("blacksmith_stun_frame_count", 8)))
	var time_ms: int = _sample_msec(context)
	@warning_ignore("integer_division")
	var frame: int = (time_ms / 80) % frame_count
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


# Confusion sheet: 8 looping frames, 150ms/cell (1.2s full cycle) — slower
# wobble pace so the lean-left → lean-right body sway reads as disoriented.
func _get_viper_confusion_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_confusion_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_confusion_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_confusion_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("viper_confusion_frame_count", 8)))
	var time_ms: int = _sample_msec(context)
	@warning_ignore("integer_division")
	var frame: int = (time_ms / 150) % frame_count
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


# Venom Edge eye-slash strike: NOT time-driven (unlike stun/confusion loops).
# Frame index is supplied by viper_skill_runtime.gd via the
# `viper_venom_edge_strike_frame` context key — that runtime advances the
# frame counter while the strike state machine is active and clears it back
# to 0 when the 8-frame strike completes. Cells 4-5 contain the bright
# X-cut peak which is the gameplay impact frame.
func _get_viper_venom_edge_strike_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_venom_edge_strike_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_venom_edge_strike_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_venom_edge_strike_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("viper_venom_edge_strike_frame_count", 8)))
	var frame: int = clamp(int(context.get("viper_venom_edge_strike_frame", 0)), 0, frame_count - 1)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


# Stationary pose: always Cell 1 (index 0) of the strike sheet — the
# arrival-pose frame where viper stands front-facing with arms drawn back
# at sides, before any slash motion begins.
func _get_viper_venom_edge_stationary_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_venom_edge_strike_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_venom_edge_strike_cell_height", 160.0))
	return Rect2(0.0, 0.0, cell_w, cell_h)


func _get_viper_throw_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_throw_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_throw_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_throw_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("viper_throw_frame_count", 8)))
	var time_ms: int = _sample_msec(context)
	@warning_ignore("integer_division")
	var frame: int = (time_ms / 60) % frame_count
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_viper_blade_fire_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_blade_fire_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_blade_fire_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_blade_fire_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("viper_blade_fire_frame_count", 8)))
	var time_ms: int = _sample_msec(context)
	@warning_ignore("integer_division")
	var frame: int = (time_ms / 60) % frame_count
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_viper_tumble_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_tumble_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_tumble_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_tumble_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("viper_tumble_frame_count", 8)))
	var time_ms: int = _sample_msec(context)
	@warning_ignore("integer_division")
	var frame: int = (time_ms / 80) % frame_count
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_viper_flying_kick_texture(context: Dictionary) -> Variant:
	var dir: int = int(context.get("viper_flying_kick_dir", 0))
	var primary_key := "viper_flying_kick_left_sheet" if dir < 0 else "viper_flying_kick_right_sheet"
	var fallback_key := "viper_flying_kick_right_sheet" if dir < 0 else "viper_flying_kick_left_sheet"
	var texture = context.get(primary_key, null)
	if texture is Texture2D:
		return texture
	return context.get(fallback_key, null)


func _get_viper_flying_kick_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_flying_kick_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_flying_kick_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_flying_kick_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("viper_flying_kick_frame_count", 8)))
	var time_ms: int = _sample_msec(context)
	@warning_ignore("integer_division")
	var frame: int = (time_ms / 70) % frame_count
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_viper_wall_flight_texture(context: Dictionary) -> Variant:
	var side: int = int(context.get("viper_marshal_wall_side", 1))
	var primary_key := "viper_wall_flight_left_sheet" if side < 0 else "viper_wall_flight_right_sheet"
	var fallback_key := "viper_wall_flight_right_sheet" if side < 0 else "viper_wall_flight_left_sheet"
	var texture = context.get(primary_key, null)
	if texture is Texture2D:
		return texture
	return context.get(fallback_key, null)


func _get_viper_wall_flight_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_wall_flight_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_wall_flight_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_wall_flight_grid_cols", 4)))
	var frame_count: int = max(1, int(context.get("viper_wall_flight_frame_count", 8)))
	var time_ms: int = _sample_msec(context)
	@warning_ignore("integer_division")
	var frame: int = (time_ms / 80) % frame_count
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_viper_wall_cling_texture(context: Dictionary) -> Variant:
	var side: int = int(context.get("viper_marshal_wall_side", 1))
	var primary_key := "viper_wall_cling_left_sheet" if side < 0 else "viper_wall_cling_right_sheet"
	var fallback_key := "viper_wall_cling_right_sheet" if side < 0 else "viper_wall_cling_left_sheet"
	var texture = context.get(primary_key, null)
	if texture is Texture2D:
		return texture
	return context.get(fallback_key, null)


func _get_viper_wall_cling_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("viper_wall_cling_cell_width", 160.0))
	var cell_h: float = float(context.get("viper_wall_cling_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("viper_wall_cling_grid_cols", 4)))
	var time_ms: int = _sample_msec(context)
	@warning_ignore("integer_division")
	var frame: int = 3 + ((time_ms / 250) % 2)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_player_directional_attack_texture(context: Dictionary) -> Variant:
	var side: int = int(context.get("player_hit_side", context.get("player_walk_direction", 1)))
	# 세린 칼 휘두르기 변형(월담야습 좌클릭 검기 / 검기파 참격): 같은 8f 타격 프레임
	# 계약을 타되 발차기 시트 대신 칼 시트를 고른다. 시트가 없으면 기본 타격으로 폴백.
	if str(context.get("player_hit_variant", "")) == "viper_slash" and bool(context.get("has_viper_slash_sheet", false)):
		var slash_primary := "viper_slash_left_sheet" if side < 0 else "viper_slash_right_sheet"
		var slash_fallback := "viper_slash_right_sheet" if side < 0 else "viper_slash_left_sheet"
		var slash_texture = context.get(slash_primary, null)
		if slash_texture is Texture2D:
			return slash_texture
		slash_texture = context.get(slash_fallback, null)
		if slash_texture is Texture2D:
			return slash_texture
	var primary_key := "player_attack_left_sheet" if side < 0 else "player_attack_right_sheet"
	var fallback_key := "player_attack_right_sheet" if side < 0 else "player_attack_left_sheet"
	var texture = context.get(primary_key, null)
	if texture is Texture2D:
		return texture
	return context.get(fallback_key, null)


func _get_player_directional_attack_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("player_directional_attack_cell_width", 160.0))
	var cell_h: float = float(context.get("player_directional_attack_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("player_directional_attack_grid_cols", PLAYER_DIRECTIONAL_ATTACK_GRID_COLS)))
	var grid_rows: int = max(1, int(context.get("player_directional_attack_grid_rows", PLAYER_DIRECTIONAL_ATTACK_GRID_ROWS)))
	var max_frame: int = grid_cols * grid_rows - 1
	var frame: int = clamp(int(context.get("player_hit_frame", 0)), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


# Legacy Smasher attack sheet: 4x2 grid (4 columns x 2 rows), 8 frames total, default
# cell 344x384. Maps `player_hit_frame` (0..7) onto the grid: row = frame // 4,
# col = frame % 4. Defaults match the shipped 1376x768 PNG.
const PLAYER_ATTACK_GRID_COLS := 4
const PLAYER_ATTACK_GRID_ROWS := 2


func _get_player_attack_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("player_attack_cell_width", 344.0))
	var cell_h: float = float(context.get("player_attack_cell_height", 384.0))
	var max_frame: int = PLAYER_ATTACK_GRID_COLS * PLAYER_ATTACK_GRID_ROWS - 1
	var frame: int = clamp(int(context.get("player_hit_frame", 0)), 0, max_frame)
	var col: int = frame % PLAYER_ATTACK_GRID_COLS
	@warning_ignore("integer_division")
	var row: int = int(frame / PLAYER_ATTACK_GRID_COLS)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


# Commando pistol-fire sheet: 4x2 grid, 8 frames, back view. Cell size is
# derived from the actual texture so the helper works regardless of the
# source PNG resolution (current ship asset is 1264x848 -> cell 316x424).
# Frame 0..3 = windup (raise the pistol), 4 = muzzle flash, 5 = smoke,
# 6 = lowering, 7 = return to ready.
func _get_commando_pistol_fire_sprite_region(context: Dictionary, texture: Texture2D) -> Rect2:
	var grid_cols: int = max(1, int(context.get("commando_pistol_fire_grid_cols", 4)))
	var grid_rows: int = max(1, int(context.get("commando_pistol_fire_grid_rows", 2)))
	var max_frame: int = max(0, int(context.get("commando_pistol_fire_frame_count", grid_cols * grid_rows)) - 1)
	var frame: int = clamp(int(context.get("commando_pistol_fire_frame", 0)), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	var texture_size: Vector2 = texture.get_size()
	var cell_w: float = texture_size.x / float(grid_cols)
	var cell_h: float = texture_size.y / float(grid_rows)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_commando_weapon_fire_sprite_region(context: Dictionary, texture: Texture2D) -> Rect2:
	var grid_cols: int = max(1, int(context.get("commando_weapon_fire_grid_cols", 4)))
	var grid_rows: int = max(1, int(context.get("commando_weapon_fire_grid_rows", 2)))
	var max_frame: int = max(0, int(context.get("commando_weapon_fire_frame_count", grid_cols * grid_rows)) - 1)
	var frame: int = clamp(int(context.get("commando_weapon_fire_frame", 0)), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	var texture_size: Vector2 = texture.get_size()
	var cell_w: float = texture_size.x / float(grid_cols)
	var cell_h: float = texture_size.y / float(grid_rows)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_commando_radio_call_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("commando_radio_call_cell_width", 160.0))
	var cell_h: float = float(context.get("commando_radio_call_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("commando_radio_call_grid_cols", 4)))
	var max_frame: int = max(0, int(context.get("commando_radio_call_frame_count", 8)) - 1)
	var frame: int = clamp(int(context.get("commando_radio_call_frame", 0)), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


# Commando ball-strike attack sheet: 640x320 PNG, 4x2 grid, 8 frames at
# cell 160x160, back view. Squat-uppercut sequence: F0 standing ready,
# F1-F3 squat coil, F4-F5 rising uppercut (F5 ball-contact peak),
# F6-F7 follow-through and recover. The frame index comes from
# `player_hit_frame` because the actor context advertises a hit frame
# count of 8 when the commando attack sheet is loaded.
func _get_commando_attack_sprite_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("commando_attack_cell_width", 160.0))
	var cell_h: float = float(context.get("commando_attack_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("commando_attack_grid_cols", 4)))
	var max_frame: int = max(0, int(context.get("commando_attack_frame_count", 8)) - 1)
	var frame: int = clamp(int(context.get("player_hit_frame", 0)), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_player_directional_walk_texture(context: Dictionary) -> Variant:
	var direction: int = int(context.get("player_walk_direction", 1))
	var texture_key := "player_walk_left_texture" if direction < 0 else "player_walk_right_texture"
	return context.get(texture_key, null)


func _get_player_directional_dash_texture(context: Dictionary) -> Variant:
	var direction: int = int(context.get("player_walk_direction", 1))
	var primary_key := "player_dash_left_texture" if direction < 0 else "player_dash_right_texture"
	var fallback_key := "player_dash_right_texture" if direction < 0 else "player_dash_left_texture"
	var texture = context.get(primary_key, null)
	if texture is Texture2D:
		return texture
	return context.get(fallback_key, null)


func _get_player_directional_dash_region(context: Dictionary, frame_override: int = -1) -> Rect2:
	var cell_w: float = float(context.get("player_directional_dash_cell_width", 160.0))
	var cell_h: float = float(context.get("player_directional_dash_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("player_directional_dash_grid_cols", DEFAULT_PLAYER_DIRECTIONAL_DASH_GRID_COLS)))
	var max_frame: int = max(0, int(context.get("player_directional_dash_frame_count", DEFAULT_PLAYER_DIRECTIONAL_DASH_FRAME_COUNT)) - 1)
	var frame: int = clamp(frame_override if frame_override >= 0 else _get_player_directional_dash_frame(context), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_player_directional_dash_frame(context: Dictionary) -> int:
	var max_frame: int = max(0, int(context.get("player_directional_dash_frame_count", DEFAULT_PLAYER_DIRECTIONAL_DASH_FRAME_COUNT)) - 1)
	var fallback_frame: int = clamp(int(context.get("player_sprite_frame", 0)), 0, max_frame)
	if not _should_use_smasher_dash_hold_sequence(context, max_frame):
		return fallback_frame
	var elapsed_frames: float = max(0.0, float(context.get("dash_elapsed_frames", 0.0)))
	var remaining_frames: float = max(0.0, float(context.get("dash_timer", 0.0)))
	var total_frames: float = elapsed_frames + remaining_frames
	if total_frames <= 0.001:
		return fallback_frame
	var progress: float = clamp(elapsed_frames / total_frames, 0.0, 1.0)
	var contract: Dictionary = _get_dash_sequence_contract(context)
	var start_frame: int = min(int(contract["start"]), max_frame)
	var hold_frame: int = min(int(contract["hold"]), max_frame)
	var hold_start_progress: float = float(contract["hold_start"])
	if hold_frame <= start_frame:
		return fallback_frame
	if progress >= hold_start_progress:
		return hold_frame
	var lead_progress: float = clamp(progress / hold_start_progress, 0.0, 0.999)
	var span: int = max(1, hold_frame - start_frame + 1)
	return clamp(start_frame + int(floor(lead_progress * float(span))), start_frame, hold_frame)


func _should_use_smasher_dash_hold_sequence(context: Dictionary, max_frame: int) -> bool:
	if not bool(context.get("dash_active", false)):
		return false
	return _character_has_dash_hold_sequence(context, max_frame)


## 활주 홀드 시퀀스(0→홀드 프레임 후 유지) 계약이 있는 캐릭터인가. 활주 진행/후딜 복귀 공용.
func _character_has_dash_hold_sequence(context: Dictionary, max_frame: int) -> bool:
	var character_type: String = str(context.get("selected_character_type", "smasher"))
	if character_type == "viper":
		return max_frame >= VIPER_DASH_HOLD_FRAME
	if character_type == "soldier" or character_type == "commando":
		return max_frame >= COMMANDO_DASH_HOLD_FRAME
	if character_type == "blacksmith":
		return max_frame >= BLACKSMITH_DASH_HOLD_FRAME
	if max_frame < SMASHER_DASH_HOLD_FRAME:
		return false
	return character_type == "smasher"


# 캐릭터별 활주 홀드 시퀀스 상수 {start, hold, hold_start}.
func _get_dash_sequence_contract(context: Dictionary) -> Dictionary:
	var character_type: String = str(context.get("selected_character_type", "smasher"))
	if character_type == "viper":
		return {"start": VIPER_DASH_SEQUENCE_START_FRAME, "hold": VIPER_DASH_HOLD_FRAME, "hold_start": VIPER_DASH_HOLD_START_PROGRESS}
	if character_type == "soldier" or character_type == "commando":
		return {"start": COMMANDO_DASH_SEQUENCE_START_FRAME, "hold": COMMANDO_DASH_HOLD_FRAME, "hold_start": COMMANDO_DASH_HOLD_START_PROGRESS}
	if character_type == "blacksmith":
		return {"start": BLACKSMITH_DASH_SEQUENCE_START_FRAME, "hold": BLACKSMITH_DASH_HOLD_FRAME, "hold_start": BLACKSMITH_DASH_HOLD_START_PROGRESS}
	return {"start": SMASHER_DASH_SEQUENCE_START_FRAME, "hold": SMASHER_DASH_HOLD_FRAME, "hold_start": SMASHER_DASH_HOLD_START_PROGRESS}


## 활주 후딜 복귀 모션을 그릴 상태인가: 활주는 끝났고(dash_active false) 후딜이 돌고 있으며
## (후딜 생략 스킬이면 total 0 → 복귀 없음) 방향 활주 시트와 홀드 시퀀스 계약이 있는 캐릭터.
func _is_dash_recovery_return_active(context: Dictionary) -> bool:
	if bool(context.get("dash_active", false)) or not bool(context.get("dash_recovering", false)):
		return false
	if not bool(context.get("has_player_directional_dash_sheet", false)):
		return false
	if float(context.get("dash_recovery_total_frames", 0.0)) <= 0.0:
		return false
	var max_frame: int = max(0, int(context.get("player_directional_dash_frame_count", DEFAULT_PLAYER_DIRECTIONAL_DASH_FRAME_COUNT)) - 1)
	return _character_has_dash_hold_sequence(context, max_frame)


## 마지막 활주 방향의 전용 복귀 시트. 없으면 null(→ 활주 시트 되감기 폴백).
func _get_player_dash_recover_texture(context: Dictionary) -> Variant:
	var direction: int = int(context.get("player_walk_direction", 1))
	var primary_key := "player_dash_recover_left_texture" if direction < 0 else "player_dash_recover_right_texture"
	var fallback_key := "player_dash_recover_right_texture" if direction < 0 else "player_dash_recover_left_texture"
	var texture = context.get(primary_key, null)
	if texture is Texture2D:
		return texture
	var fallback = context.get(fallback_key, null)
	return fallback if fallback is Texture2D else null


## 후딜 진행(0→1)을 복귀 프레임으로 사상한다. 앞 80% 에 걸쳐 전용 복귀 시트는 0→마지막으로
## 순재생, 되감기 폴백은 홀드 프레임→시작 프레임으로; 나머지는 끝 프레임(서 있는 앵커 포즈)을 든다.
func _get_player_dash_recovery_frame(context: Dictionary) -> int:
	var progress: float = clamp(float(context.get("dash_recovery_progress", 1.0)), 0.0, 1.0)
	if _get_player_dash_recover_texture(context) is Texture2D:
		var last_frame: int = DASH_RECOVER_SHEET_FRAME_COUNT - 1
		if progress >= DASH_RECOVERY_RETURN_END_PROGRESS:
			return last_frame
		var play_progress: float = clamp(progress / DASH_RECOVERY_RETURN_END_PROGRESS, 0.0, 0.999)
		return clamp(int(floor(play_progress * float(DASH_RECOVER_SHEET_FRAME_COUNT))), 0, last_frame)
	var max_frame: int = max(0, int(context.get("player_directional_dash_frame_count", DEFAULT_PLAYER_DIRECTIONAL_DASH_FRAME_COUNT)) - 1)
	var contract: Dictionary = _get_dash_sequence_contract(context)
	var start_frame: int = min(int(contract["start"]), max_frame)
	var hold_frame: int = min(int(contract["hold"]), max_frame)
	if hold_frame <= start_frame:
		return start_frame
	if progress >= DASH_RECOVERY_RETURN_END_PROGRESS:
		return start_frame
	var return_progress: float = clamp(progress / DASH_RECOVERY_RETURN_END_PROGRESS, 0.0, 0.999)
	var span: int = max(1, hold_frame - start_frame + 1)
	return clamp(hold_frame - int(floor(return_progress * float(span))), start_frame, hold_frame)


func _get_cell_region(frame: int, grid_cols: int, cell_w: float, cell_h: float) -> Rect2:
	var safe_cols: int = max(1, grid_cols)
	var col: int = frame % safe_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / safe_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


# 호란 무기 오버레이: 그립 앵커(셀 좌표)를 몸 rect 로 사상하고, 위를 향한 무기 그림을 조준 각만큼
# 앵커 축으로 돌려 4점 쿼드로 그린다(GRT-061: 호출자 변환을 건드리지 않고 게임 좌표 점을 직접
# 변환, GRT-066: 텍스처 쿼드는 draw_primitive). 반동은 총구 반대 방향 평행이동.
func _draw_commando_aim_overlay(canvas: CanvasItem, context: Dictionary, player_visual_rect: Rect2) -> void:
	if _resolve_only:
		return
	var overlay_texture = context.get("commando_aim_overlay_texture", null)
	if not (overlay_texture is Texture2D):
		return
	if not fill_commando_aim_overlay_quad(context, player_visual_rect, _aim_overlay_points):
		return
	var overlay_texture_typed: Texture2D = overlay_texture
	var modulate: Color = _as_color(context.get("player_sprite_modulate", Color.WHITE), Color.WHITE)
	for index in range(4):
		_aim_overlay_colors[index] = modulate
	canvas.draw_primitive(_aim_overlay_points, _aim_overlay_colors, _aim_overlay_uvs, overlay_texture_typed)


# 오버레이 쿼드 계산(순수 함수, 씰이 직접 호출). out_points 는 4점 배열이며 [0]=왼쪽 위 …
# 시계 방향. 그릴 게 없으면 false. 앵커·크기·피벗은 셀(160) 단위라 몸 rect 배율을 곱한다.
static func fill_commando_aim_overlay_quad(context: Dictionary, player_visual_rect: Rect2, out_points: PackedVector2Array) -> bool:
	if out_points.size() < 4:
		return false
	var anchor: Vector2 = context.get("commando_aim_anchor", Vector2.ZERO)
	if anchor == Vector2.ZERO:
		return false
	var cell_scale: Vector2 = player_visual_rect.size / Vector2(160.0, 160.0)
	var draw_size: Vector2 = (context.get("commando_aim_overlay_draw_size", Vector2.ZERO) as Vector2) * cell_scale
	var pivot: Vector2 = (context.get("commando_aim_overlay_pivot", Vector2.ZERO) as Vector2) * cell_scale
	if draw_size.x <= 0.0 or draw_size.y <= 0.0:
		return false
	var angle: float = deg_to_rad(float(context.get("commando_aim_angle_degrees", 0.0)))
	var axis_x := Vector2(cos(angle), sin(angle))
	var axis_y := Vector2(-sin(angle), cos(angle))
	var recoil_px: float = float(context.get("commando_aim_recoil_px", 0.0)) * cell_scale.y
	var anchor_world: Vector2 = player_visual_rect.position + anchor * cell_scale + axis_y * recoil_px
	var top_left: Vector2 = anchor_world - axis_x * pivot.x - axis_y * pivot.y
	out_points[0] = top_left
	out_points[1] = top_left + axis_x * draw_size.x
	out_points[2] = top_left + axis_x * draw_size.x + axis_y * draw_size.y
	out_points[3] = top_left + axis_y * draw_size.y
	return true


func _get_player_directional_walk_region(context: Dictionary) -> Rect2:
	var cell_w: float = float(context.get("player_directional_walk_cell_width", 160.0))
	var cell_h: float = float(context.get("player_directional_walk_cell_height", 160.0))
	var grid_cols: int = max(1, int(context.get("player_directional_walk_grid_cols", DEFAULT_PLAYER_DIRECTIONAL_WALK_GRID_COLS)))
	var max_frame: int = max(0, int(context.get("player_directional_walk_frame_count", DEFAULT_PLAYER_DIRECTIONAL_WALK_FRAME_COUNT)) - 1)
	var frame: int = clamp(int(context.get("player_sprite_frame", 0)), 0, max_frame)
	var col: int = frame % grid_cols
	@warning_ignore("integer_division")
	var row: int = int(frame / grid_cols)
	return Rect2(float(col) * cell_w, float(row) * cell_h, cell_w, cell_h)


func _get_player_sprite_region(context: Dictionary) -> Rect2:
	var frame_x: float = float(context.get("player_sprite_frame_width", 250.0)) * float(context.get("player_sprite_frame", 0))
	return Rect2(frame_x, 0.0, float(context.get("player_sprite_frame_width", 250.0)), float(context.get("player_sprite_frame_height", 120.0)))


func _draw_texture_with_customization_overlays(
	canvas: CanvasItem,
	texture: Texture2D,
	dest_rect: Rect2,
	source_rect: Rect2,
	context: Dictionary,
	motion_id: String,
	frame_index: int,
	direction: String,
	metadata: Dictionary,
	enable_silhouette_rim: bool = false
) -> void:
	if _resolve_only:
		_draw_texture_region(canvas, texture, dest_rect, source_rect, context, false, enable_silhouette_rim)
		return
	var overlay_metadata: Dictionary = metadata.duplicate(true)
	overlay_metadata["direction"] = direction
	var base_plan: Dictionary = customization_overlay_renderer.build_base_plan(
		motion_id,
		frame_index,
		dest_rect,
		source_rect,
		context,
		overlay_metadata
	)
	var socket_cell_size := Vector2(
		float(metadata.get("cell_width", 0.0)),
		float(metadata.get("cell_height", 0.0))
	)
	socket_glow_renderer.draw_under_glow(canvas, context, motion_id, frame_index, direction, dest_rect, socket_cell_size)
	customization_overlay_renderer.draw_layer(canvas, context, base_plan, "back")
	_draw_texture_region(canvas, texture, dest_rect, source_rect, context, false, enable_silhouette_rim)
	customization_overlay_renderer.draw_layer(canvas, context, base_plan, "front")
	socket_glow_renderer.draw_debug_markers(canvas, context, motion_id, frame_index, direction, dest_rect, socket_cell_size)


func _get_hit_direction(context: Dictionary) -> String:
	return "left" if int(context.get("player_hit_side", context.get("player_walk_direction", 1))) < 0 else "right"


func _get_walk_direction(context: Dictionary) -> String:
	return "left" if int(context.get("player_walk_direction", 1)) < 0 else "right"


func _get_move_motion_id(context: Dictionary) -> String:
	return "dash" if bool(context.get("dash_active", false)) else "walk"


func _draw_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	dest_rect: Rect2,
	source_rect: Rect2,
	context: Dictionary,
	flip_h: bool = false,
	enable_silhouette_rim: bool = false
) -> void:
	if _resolve_only:
		_resolved_sprite = {"texture": texture, "region": source_rect, "flip_h": flip_h}
		return
	# 지굴왕 비전 땅굴파기: 지면선 아래로 묻힌 몸은 그리지 않는다. 목적지와 원본을 같은
	# 비율로 아래에서 잘라 몸 윗부분만 남긴다(액터 렌더러가 묻힌 만큼 rect 를 내려 준다).
	var ground_clip_y: float = float(context.get("player_sprite_ground_clip_y", INF))
	if ground_clip_y < dest_rect.end.y and dest_rect.size.y > 0.0:
		var visible_height: float = ground_clip_y - dest_rect.position.y
		if visible_height <= 0.5:
			return
		var visible_ratio: float = visible_height / dest_rect.size.y
		dest_rect = Rect2(dest_rect.position, Vector2(dest_rect.size.x, visible_height))
		source_rect = Rect2(source_rect.position, Vector2(source_rect.size.x, source_rect.size.y * visible_ratio))
	var sprite_modulate: Color = _get_player_sprite_modulate(context)
	var angle_degrees: float = float(context.get("player_sprite_rotation_degrees", 0.0))
	_last_drawn_sprite = {
		"texture": texture, "region": source_rect, "dest_rect": dest_rect,
		"flip_h": flip_h, "angle_degrees": angle_degrees,
		"modulate_alpha": sprite_modulate.a,
	}
	if abs(angle_degrees) <= 0.01:
		if not flip_h and _viper_wall_leap_body_heat_should_apply(context):
			_draw_with_viper_wall_leap_body_heat(canvas, texture, dest_rect, source_rect, context, sprite_modulate)
			return
		if flip_h:
			_draw_flipped_texture_region(canvas, texture, source_rect, dest_rect, sprite_modulate)
		else:
			if enable_silhouette_rim and _silhouette_rim_should_apply(context, texture, dest_rect):
				_draw_with_silhouette_rim(canvas, texture, dest_rect, source_rect, context, sprite_modulate)
			else:
				canvas.draw_texture_rect_region(texture, dest_rect, source_rect, sprite_modulate, false, true)
		return
	_draw_rotated_texture_region(canvas, texture, source_rect, dest_rect.get_center(), dest_rect.size, angle_degrees, sprite_modulate, flip_h)


func _viper_wall_leap_body_heat_should_apply(context: Dictionary) -> bool:
	return (
		bool(context.get("viper_wall_leap_raid_body_heat_active", false))
		and float(context.get("viper_wall_leap_raid_body_heat_ratio", 0.0)) > 0.001
	)


func _draw_with_viper_wall_leap_body_heat(
	canvas: CanvasItem,
	texture: Texture2D,
	dest_rect: Rect2,
	source_rect: Rect2,
	context: Dictionary,
	sprite_modulate: Color
) -> void:
	var material := _get_viper_wall_leap_body_heat_material()
	if material == null:
		canvas.draw_texture_rect_region(texture, dest_rect, source_rect, sprite_modulate, false, true)
		return
	material.set_shader_parameter("body_heat_ratio", clampf(float(context.get("viper_wall_leap_raid_body_heat_ratio", 0.0)), 0.0, 1.0))
	var previous_material: Material = canvas.material
	canvas.material = material
	canvas.draw_texture_rect_region(texture, dest_rect, source_rect, Color(1.0, 1.0, 1.0, sprite_modulate.a), false, true)
	canvas.material = previous_material


func _get_viper_wall_leap_body_heat_material() -> ShaderMaterial:
	if _viper_wall_leap_body_heat_material != null:
		return _viper_wall_leap_body_heat_material
	var material := ShaderMaterial.new()
	material.shader = ViperWallLeapBodyHeatShader
	_viper_wall_leap_body_heat_material = material
	return _viper_wall_leap_body_heat_material


func _silhouette_rim_should_apply(context: Dictionary, texture: Texture2D, dest_rect: Rect2) -> bool:
	if texture == null:
		return false
	if not bool(context.get("stage1_player_silhouette_rim_enabled", true)):
		return false
	var intensity: float = clamp(
		float(context.get("stage1_player_rim_intensity", DEFAULT_PLAYER_SILHOUETTE_RIM_INTENSITY)),
		0.0,
		1.0
	)
	if intensity <= 0.001 or dest_rect.size.x <= 0.0 or dest_rect.size.y <= 0.0:
		return false
	return true


func _draw_with_silhouette_rim(
	canvas: CanvasItem,
	texture: Texture2D,
	dest_rect: Rect2,
	source_rect: Rect2,
	context: Dictionary,
	sprite_modulate: Color
) -> void:
	if canvas == null:
		return
	var material: ShaderMaterial = _get_silhouette_rim_material()
	if material == null:
		canvas.draw_texture_rect_region(texture, dest_rect, source_rect, sprite_modulate, false, true)
		return
	var intensity: float = clamp(
		float(context.get("stage1_player_rim_intensity", DEFAULT_PLAYER_SILHOUETTE_RIM_INTENSITY)),
		0.0,
		1.0
	)
	material.set_shader_parameter("rim_intensity", intensity)
	material.set_shader_parameter("rim_color", _as_color(
		context.get("stage1_player_rim_color", Color(0.85, 0.95, 1.0, 1.0)),
		Color(0.85, 0.95, 1.0, 1.0)
	))
	material.set_shader_parameter("rim_offset_px", float(context.get(
		"stage1_player_rim_offset_px",
		PLAYER_SILHOUETTE_RIM_OFFSET_PX
	)))
	material.set_shader_parameter("sprite_pixel_size", Vector2(
		max(1.0, float(texture.get_width())),
		max(1.0, float(texture.get_height()))
	))
	var prev_material: Material = canvas.material
	canvas.material = material
	canvas.draw_texture_rect_region(texture, dest_rect, source_rect, sprite_modulate, false, true)
	canvas.material = prev_material


func _get_silhouette_rim_material() -> ShaderMaterial:
	if _silhouette_rim_material != null:
		return _silhouette_rim_material
	var material := ShaderMaterial.new()
	material.shader = CharacterTopdownRimShader
	material.set_shader_parameter("rim_intensity", DEFAULT_PLAYER_SILHOUETTE_RIM_INTENSITY)
	material.set_shader_parameter("rim_color", Color(0.85, 0.95, 1.0, 1.0))
	material.set_shader_parameter("rim_offset_px", PLAYER_SILHOUETTE_RIM_OFFSET_PX)
	_silhouette_rim_material = material
	return _silhouette_rim_material


# 신령환 빙의 — 스프라이트 시트가 없는 캐릭터(옵티머스 플레이스홀더 / 평면 rect
# 패들)용 절차 폴백. 구 글리치 폴백의 시안 스캔라인(~10 draw)을 대체한다.
# 스캔라인은 "해킹된 화면"이라 신령 빙의와 어휘가 정반대였다.
# 좌우 끝에 신기 호(弧)를 걸어 "양쪽에서 붙잡혀 있다"를 읽히게 한다. 3 draw 고정.
func _draw_possession_paddle_fallback(
	canvas: CanvasItem,
	player_pos: Vector2,
	paddle_size: Vector2,
	shake_offset: Vector2
) -> void:
	var rect := Rect2(player_pos + shake_offset, paddle_size)
	canvas.draw_rect(rect.grow(2.0), POSSESSION_FALLBACK_HALO, false, 2.0)
	var grip_radius: float = max(5.0, paddle_size.y * 0.30)
	var mid_y: float = rect.position.y + rect.size.y * 0.5
	canvas.draw_arc(
		Vector2(rect.position.x, mid_y), grip_radius, PI * 0.3, PI * 1.7, 14,
		POSSESSION_FALLBACK_GRIP, 2.5, true
	)
	canvas.draw_arc(
		Vector2(rect.end.x, mid_y), grip_radius, PI * 1.3, PI * 2.7, 14,
		POSSESSION_FALLBACK_GRIP, 2.5, true
	)


func _draw_rotated_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	source_rect: Rect2,
	center: Vector2,
	draw_size: Vector2,
	angle_degrees: float,
	sprite_modulate: Color,
	flip_h: bool = false
) -> void:
	var texture_size: Vector2 = texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return

	var half_size: Vector2 = draw_size * 0.5
	var radians: float = deg_to_rad(angle_degrees)
	var cos_a: float = cos(radians)
	var sin_a: float = sin(radians)
	var offsets := [
		Vector2(-half_size.x, -half_size.y),
		Vector2(half_size.x, -half_size.y),
		Vector2(half_size.x, half_size.y),
		Vector2(-half_size.x, half_size.y),
	]
	var points := PackedVector2Array()
	for offset in offsets:
		points.append(center + Vector2(
			offset.x * cos_a - offset.y * sin_a,
			offset.x * sin_a + offset.y * cos_a
		))

	var uv_min := Vector2(source_rect.position.x / texture_size.x, source_rect.position.y / texture_size.y)
	var uv_max := Vector2(source_rect.end.x / texture_size.x, source_rect.end.y / texture_size.y)
	var uvs := PackedVector2Array([
		Vector2(uv_max.x, uv_min.y) if flip_h else Vector2(uv_min.x, uv_min.y),
		Vector2(uv_min.x, uv_min.y) if flip_h else Vector2(uv_max.x, uv_min.y),
		Vector2(uv_min.x, uv_max.y) if flip_h else Vector2(uv_max.x, uv_max.y),
		Vector2(uv_max.x, uv_max.y) if flip_h else Vector2(uv_min.x, uv_max.y),
	])
	var colors := PackedColorArray([sprite_modulate, sprite_modulate, sprite_modulate, sprite_modulate])
	canvas.draw_polygon(points, colors, uvs, texture)


func _draw_flipped_texture_region(
	canvas: CanvasItem,
	texture: Texture2D,
	source_rect: Rect2,
	target_rect: Rect2,
	modulate: Color
) -> void:
	var texture_size: Vector2 = texture.get_size()
	if texture_size.x <= 0.0 or texture_size.y <= 0.0:
		return
	var points := PackedVector2Array([
		target_rect.position,
		Vector2(target_rect.end.x, target_rect.position.y),
		target_rect.end,
		Vector2(target_rect.position.x, target_rect.end.y),
	])
	var uv_min := Vector2(source_rect.position.x / texture_size.x, source_rect.position.y / texture_size.y)
	var uv_max := Vector2(source_rect.end.x / texture_size.x, source_rect.end.y / texture_size.y)
	var uvs := PackedVector2Array([
		Vector2(uv_max.x, uv_min.y),
		Vector2(uv_min.x, uv_min.y),
		Vector2(uv_min.x, uv_max.y),
		Vector2(uv_max.x, uv_max.y),
	])
	var colors := PackedColorArray([modulate, modulate, modulate, modulate])
	canvas.draw_polygon(points, colors, uvs, texture)


func _as_color(value, fallback: Color) -> Color:
	return Stage1ContextReader.as_color(value, fallback)


func _get_player_sprite_modulate(context: Dictionary) -> Color:
	var modulate := Color.WHITE
	if bool(context.get("soul_burst_dash_active", false)):
		modulate = _multiply_rgb(modulate, Color(0.82, 0.42, 1.18, 1.0))
	if bool(context.get("dash_recovering", false)):
		modulate = _multiply_rgb(modulate, _get_dash_recovery_modulate())
	modulate = _multiply_rgb(modulate, _as_color(context.get("player_sprite_modulate", Color.WHITE), Color.WHITE))
	return modulate


func _get_dash_recovery_modulate() -> Color:
	var pulse: float = 0.6 + 0.4 * sin(float(Time.get_ticks_msec()) * 0.02)
	return Color(
		(180.0 * pulse) / 255.0,
		(120.0 * pulse) / 255.0,
		(200.0 * pulse) / 255.0,
		1.0
	)


func _multiply_rgb(color: Color, modulate: Color) -> Color:
	return Color(color.r * modulate.r, color.g * modulate.g, color.b * modulate.b, color.a * modulate.a)
