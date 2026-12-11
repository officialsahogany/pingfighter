extends "res://scripts/core/battle_field_fx_host.gd"

const Assets := preload("res://scripts/stages/stage5/stage5_danhong_assets.gd")
const WidthPolicy := preload("res://scripts/core/battle_playfield_width_policy.gd")
const WritheEmberMaterial := preload("res://scripts/effects/writhe_ember_material.gd")

# Boot default only. sync_state() resizes the clip to the context width so the
# 1334 full-bleed field is not cut at the 760 authored edge.
const FIELD_SIZE := Vector2(760.0, 750.0)
const TALISMAN_SLOTS := 3
const ROPE_LINK_SLOTS := 2
const VANISH_SLOTS := 3


class BitmapLayer:
	extends Control
	var state: Dictionary = {}
	var shake := Vector2.ZERO

	func _draw() -> void:
		for fire: Dictionary in state.get("fires", []):
			var age := float(fire["age"])
			var x := float(fire["x"])
			var bottom := float(fire["bottom"])
			if age < 1.0:
				_stamp("seal", Rect2(Vector2(x - 38.0, bottom - 55.0) + shake, Vector2(76.0, 40.0)), Color(1.0, 0.72, 0.44, 0.55 + age * 0.45))
			else:
				var texture := Assets.get_texture("flame")
				if texture != null:
					var frame := clampi(int((age - 1.0) / 0.35 * 16.0), 0, 15)
					var region := Rect2(Vector2(float(frame % 4), floorf(float(frame) / 4.0)) * 256.0, Vector2(256.0, 256.0))
					draw_texture_rect_region(texture, Rect2(Vector2(x - 43.0, bottom - 205.0) + shake, Vector2(86.0, 215.0)), region, Color(1.0, 1.0, 1.0, 0.88))

	func _stamp(key: String, rect: Rect2, tint: Color) -> void:
		var texture := Assets.get_texture(key)
		if texture != null:
			draw_texture_rect(texture, rect, false, tint)


var _clip: Control
var _paint: BitmapLayer
var _fx_root: Node2D

var _mix_mat: CanvasItemMaterial
var _add_mat: CanvasItemMaterial
var _ember_shader_mat: ShaderMaterial
var _ember_preset_enraged := false

# Golden-rope modular energy ribbons linking alive talismans
var _rope_links: Array[Sprite2D] = []

# Alive swaying talisman rigs (3 slots: MIX ash backplate + ADD seal halo + crisp pixel talisman + ambient ember particles)
var _talisman_pivots: Array[Node2D] = []
var _talisman_ash_mix: Array[Sprite2D] = []
var _talisman_seal_glow: Array[Sprite2D] = []
var _talisman_paper_sprites: Array[Sprite2D] = []
var _talisman_ambient_particles: Array[GPUParticles2D] = []

# Burning-paper vanish / dissolve burst rigs (3 slots)
var _vanish_pivots: Array[Node2D] = []
var _vanish_ash_mix: Array[Sprite2D] = []
var _vanish_seal_glow: Array[Sprite2D] = []
var _vanish_arc_a: Array[Sprite2D] = []
var _vanish_arc_b: Array[Sprite2D] = []
var _vanish_paper_curl_pivots: Array[Node2D] = []
var _vanish_paper_ghosts: Array[Sprite2D] = []
var _vanish_cinder_bursts: Array[GPUParticles2D] = []
var _vanish_triggered_ids: Dictionary = {}

# Barrier open/close tween envelope
var _barrier_env := 0.0
var _barrier_was_active := false
var _barrier_tween: Tween


static func field_size(context: Dictionary) -> Vector2:
	return Vector2(maxf(1.0, float(context.get("width", WidthPolicy.DEFAULT_PLAYFIELD_WIDTH))), float(context.get("height", WidthPolicy.PLAYFIELD_HEIGHT)))


func _apply_field_size(size: Vector2) -> void:
	if not _clip.size.is_equal_approx(size):
		_clip.size = size
	if not _paint.size.is_equal_approx(size):
		_paint.size = size


func prewarm_node_pipeline() -> void:
	if _clip != null:
		return
	_clip = Control.new()
	_clip.name = "DanhongPlayfieldClip"
	_clip.clip_contents = true
	_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_clip.size = FIELD_SIZE
	add_child(_clip)

	_paint = BitmapLayer.new()
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paint.size = FIELD_SIZE
	_paint.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_clip.add_child(_paint)

	_fx_root = Node2D.new()
	_fx_root.name = "DanhongModularVfxRoot"
	_clip.add_child(_fx_root)

	_mix_mat = CanvasItemMaterial.new()
	_mix_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_MIX
	_add_mat = CanvasItemMaterial.new()
	_add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_ember_shader_mat = WritheEmberMaterial.build_material("danhong_talisman_ember")

	_build_rope_links()
	_build_talisman_slots()
	_build_vanish_slots()

	top_level = true
	z_as_relative = false
	z_index = 6
	hide()


func _make_vfx_sprite(asset_key: String, mat: Material, z_ord: int, nearest: bool = false) -> Sprite2D:
	var sp := Sprite2D.new()
	sp.centered = true
	sp.texture = Assets.get_texture(asset_key)
	sp.material = mat
	sp.z_index = z_ord
	sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if nearest else CanvasItem.TEXTURE_FILTER_LINEAR
	sp.visible = false
	return sp


func _make_cinder_particles(amount: int, lifetime: float, one_shot: bool, explosiveness: float, speed_min: float, speed_max: float, spread_deg: float, scale_min: float, scale_max: float, z_ord: int) -> GPUParticles2D:
	var p := GPUParticles2D.new()
	p.texture = Assets.get_texture("vfx_particle")
	p.material = _add_mat
	p.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	p.amount = amount
	p.lifetime = lifetime
	p.one_shot = one_shot
	p.explosiveness = explosiveness
	p.emitting = false
	p.z_index = z_ord
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 18.0 if not one_shot else 22.0
	mat.direction = Vector3(0.0, -1.0, 0.0)
	mat.spread = spread_deg
	mat.gravity = Vector3(0.0, -95.0 if one_shot else -45.0, 0.0)
	mat.initial_velocity_min = speed_min
	mat.initial_velocity_max = speed_max
	mat.angular_velocity_min = -220.0
	mat.angular_velocity_max = 220.0
	mat.damping_min = 35.0
	mat.damping_max = 80.0
	mat.scale_min = scale_min
	mat.scale_max = scale_max
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.65, 1.0])
	grad.colors = PackedColorArray([
		Color(1.0, 0.96, 0.80, 0.96),
		Color(1.0, 0.56, 0.22, 0.92),
		Color(0.92, 0.20, 0.16, 0.55),
		Color(0.35, 0.06, 0.08, 0.0),
	])
	var grad_tex := GradientTexture1D.new()
	grad_tex.gradient = grad
	mat.color_ramp = grad_tex
	p.process_material = mat
	return p


func _build_rope_links() -> void:
	for _i in range(ROPE_LINK_SLOTS):
		var sp := _make_vfx_sprite("vfx_arc_trail", _ember_shader_mat, 1)
		_fx_root.add_child(sp)
		_rope_links.append(sp)


func _build_talisman_slots() -> void:
	for _i in range(TALISMAN_SLOTS):
		var pivot := Node2D.new()
		pivot.visible = false
		_fx_root.add_child(pivot)
		_talisman_pivots.append(pivot)

		var ash := _make_vfx_sprite("vfx_backplate", _mix_mat, 2)
		pivot.add_child(ash)
		_talisman_ash_mix.append(ash)

		var halo := _make_vfx_sprite("vfx_backplate", _ember_shader_mat, 3)
		pivot.add_child(halo)
		_talisman_seal_glow.append(halo)

		var paper := _make_vfx_sprite("talisman", _mix_mat, 4, true)
		pivot.add_child(paper)
		_talisman_paper_sprites.append(paper)

		var amb := _make_cinder_particles(10, 0.72, false, 0.0, 18.0, 48.0, 65.0, 0.07, 0.14, 5)
		_fx_root.add_child(amb)
		_talisman_ambient_particles.append(amb)


func _build_vanish_slots() -> void:
	for _i in range(VANISH_SLOTS):
		var pivot := Node2D.new()
		pivot.visible = false
		_fx_root.add_child(pivot)
		_vanish_pivots.append(pivot)

		var ash := _make_vfx_sprite("vfx_backplate", _mix_mat, 6)
		pivot.add_child(ash)
		_vanish_ash_mix.append(ash)

		var glow := _make_vfx_sprite("vfx_backplate", _ember_shader_mat, 7)
		pivot.add_child(glow)
		_vanish_seal_glow.append(glow)

		var arc_a := _make_vfx_sprite("vfx_arc_trail", _ember_shader_mat, 8)
		pivot.add_child(arc_a)
		_vanish_arc_a.append(arc_a)

		var arc_b := _make_vfx_sprite("vfx_arc_trail", _ember_shader_mat, 8)
		pivot.add_child(arc_b)
		_vanish_arc_b.append(arc_b)

		# Separate rotation pivot + non-uniform curling paper child (never squash+rotate on same Sprite2D)
		var curl_pivot := Node2D.new()
		pivot.add_child(curl_pivot)
		_vanish_paper_curl_pivots.append(curl_pivot)

		var ghost := _make_vfx_sprite("talisman", _mix_mat, 9, true)
		curl_pivot.add_child(ghost)
		_vanish_paper_ghosts.append(ghost)

		var burst := _make_cinder_particles(26, 0.62, true, 0.88, 65.0, 210.0, 180.0, 0.10, 0.24, 10)
		_fx_root.add_child(burst)
		_vanish_cinder_bursts.append(burst)


func _refresh_textures() -> void:
	var back_tex := Assets.get_texture("vfx_backplate")
	var part_tex := Assets.get_texture("vfx_particle")
	var arc_tex := Assets.get_texture("vfx_arc_trail")
	var tal_tex := Assets.get_texture("talisman")
	for sp in _rope_links:
		if sp.texture == null:
			sp.texture = arc_tex
	for i in range(TALISMAN_SLOTS):
		if _talisman_ash_mix[i].texture == null:
			_talisman_ash_mix[i].texture = back_tex
		if _talisman_seal_glow[i].texture == null:
			_talisman_seal_glow[i].texture = back_tex
		if _talisman_paper_sprites[i].texture == null:
			_talisman_paper_sprites[i].texture = tal_tex
		if _talisman_ambient_particles[i].texture == null:
			_talisman_ambient_particles[i].texture = part_tex
	for i in range(VANISH_SLOTS):
		if _vanish_ash_mix[i].texture == null:
			_vanish_ash_mix[i].texture = back_tex
		if _vanish_seal_glow[i].texture == null:
			_vanish_seal_glow[i].texture = back_tex
		if _vanish_arc_a[i].texture == null:
			_vanish_arc_a[i].texture = arc_tex
		if _vanish_arc_b[i].texture == null:
			_vanish_arc_b[i].texture = arc_tex
		if _vanish_paper_ghosts[i].texture == null:
			_vanish_paper_ghosts[i].texture = tal_tex
		if _vanish_cinder_bursts[i].texture == null:
			_vanish_cinder_bursts[i].texture = part_tex


func _sync_shader_preset(enraged: bool, clock: float) -> void:
	if _ember_shader_mat == null:
		return
	if _ember_preset_enraged != enraged:
		_ember_preset_enraged = enraged
		WritheEmberMaterial.apply_preset(
			_ember_shader_mat,
			"danhong_talisman_ember_enraged" if enraged else "danhong_talisman_ember"
		)
	_ember_shader_mat.set_shader_parameter("anim_time", clock)


func _update_barrier_envelope(has_alive: bool) -> void:
	if has_alive == _barrier_was_active:
		return
	_barrier_was_active = has_alive
	if _barrier_tween != null and _barrier_tween.is_valid():
		_barrier_tween.kill()
	if has_alive:
		if is_inside_tree():
			_barrier_env = 0.0
			_barrier_tween = create_tween()
			_barrier_tween.tween_property(self, "_barrier_env", 1.0, 0.24).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		else:
			_barrier_env = 1.0
	else:
		_barrier_env = 0.0


func _sync_talismans(data: Dictionary, shake: Vector2, clock: float, enraged: bool) -> void:
	var talismans: Array = data.get("talismans", [])
	var alive_centers: Array[Vector2] = []
	for i in range(TALISMAN_SLOTS):
		var pivot := _talisman_pivots[i]
		var amb := _talisman_ambient_particles[i]
		if i < talismans.size() and bool((talismans[i] as Dictionary).get("alive", false)):
			var t: Dictionary = talismans[i]
			var rect: Rect2 = t["rect"]
			var center := rect.get_center() + shake
			var tilt := float(t.get("tilt", 0.0))
			var phase := float(t.get("phase", float(i) * 2.15))
			var env := clampf(_barrier_env, 0.15, 1.0)
			var pulse := 0.5 + 0.5 * sin(clock * 4.2 + phase)
			alive_centers.append(center)

			pivot.visible = true
			pivot.position = center
			pivot.rotation = 0.0
			pivot.scale = Vector2.ONE

			# MIX dark ash depth halo behind talisman
			var ash := _talisman_ash_mix[i]
			ash.visible = true
			ash.rotation = -clock * 0.55 + phase
			ash.scale = Vector2.ONE * (0.21 + pulse * 0.025) * env
			ash.modulate = Color(0.28, 0.06, 0.06, 0.42 * env) if enraged else Color(0.22, 0.08, 0.05, 0.36 * env)

			# ADD WritheEmberMaterial sacred seal aura rotating gently behind the paper
			var halo := _talisman_seal_glow[i]
			halo.visible = true
			halo.rotation = clock * 0.85 + phase
			halo.scale = Vector2.ONE * (0.22 + pulse * 0.03) * env
			halo.modulate = Color(1.0, 1.0, 1.0, (0.52 + pulse * 0.24) * env)

			# Crisp pixel-art talisman gently swaying & breathing in place
			var paper := _talisman_paper_sprites[i]
			paper.visible = true
			paper.rotation = tilt
			var paper_tex := paper.texture
			if paper_tex != null:
				var tex_sz := paper_tex.get_size()
				var breath := 1.0 + sin(clock * 3.4 + phase) * 0.035
				paper.scale = Vector2((rect.size.x / maxf(1.0, tex_sz.x)) * breath * env, (rect.size.y / maxf(1.0, tex_sz.y)) * breath * env)
			paper.modulate = Color(1.0, 0.88, 0.84, env) if enraged else Color(1.0, 0.98, 0.94, env)

			amb.position = center + Vector2(0.0, 12.0)
			amb.emitting = true
		else:
			pivot.visible = false
			amb.emitting = false

	_update_barrier_envelope(not alive_centers.is_empty())

	# Sacred golden-rope flame tether gently linking surviving talismans
	for link_idx in range(ROPE_LINK_SLOTS):
		var rope := _rope_links[link_idx]
		if link_idx + 1 < alive_centers.size():
			var p0 := alive_centers[link_idx]
			var p1 := alive_centers[link_idx + 1]
			var diff := p1 - p0
			var dist := diff.length()
			var env := clampf(_barrier_env, 0.15, 1.0)
			rope.visible = dist > 4.0
			rope.position = (p0 + p1) * 0.5
			rope.rotation = diff.angle()
			var rtex := rope.texture
			var rw := maxf(1.0, rtex.get_size().x if rtex != null else 512.0)
			rope.scale = Vector2((dist * 1.15) / rw, 0.14 * env)
			rope.modulate = Color(1.0, 1.0, 1.0, (0.48 + 0.16 * sin(clock * 5.0 + float(link_idx))) * env)
		else:
			rope.visible = false


func _sync_vanish_bursts(data: Dictionary, shake: Vector2, enraged: bool) -> void:
	var flashes: Array = data.get("break_flashes", [])
	var live_ids: Dictionary = {}
	for i in range(VANISH_SLOTS):
		var pivot := _vanish_pivots[i]
		var burst := _vanish_cinder_bursts[i]
		if i < flashes.size():
			var flash: Dictionary = flashes[i]
			var rem := maxf(0.0, float(flash.get("remaining", 0.0)))
			var total := maxf(0.01, float(flash.get("total", 0.54)))
			var t := clampf(1.0 - rem / total, 0.0, 1.0)
			var pos: Vector2 = (flash.get("pos", Vector2.ZERO) as Vector2) + shake
			var tal_size: Vector2 = flash.get("size", Vector2(66.0, 84.0))
			var base_tilt := float(flash.get("tilt", 0.0))
			var hit_dir := float(flash.get("hit_dir", 0.0))
			var final_break := bool(flash.get("final_break", false))
			var fid := int(flash.get("id", i + 1))
			live_ids[fid] = true

			var boost := 1.28 if final_break else 1.0
			var ease_out := 1.0 - pow(1.0 - t, 3.0)
			var fade := clampf(1.0 - pow(t, 1.45), 0.0, 1.0)

			pivot.visible = true
			pivot.position = pos
			pivot.rotation = 0.0
			pivot.scale = Vector2.ONE

			# 1) MIX dark charring ash puff expanding behind the dissolving talisman
			var ash := _vanish_ash_mix[i]
			ash.visible = true
			ash.rotation = -t * 1.6 + float(i)
			ash.scale = Vector2.ONE * lerpf(0.20, 0.52 * boost, ease_out)
			ash.modulate = Color(0.18, 0.04, 0.05, 0.62 * fade)

			# 2) ADD WritheEmberMaterial sacred ember mandala bursting outward
			var glow := _vanish_seal_glow[i]
			glow.visible = true
			glow.rotation = t * 2.8 + float(i) * 1.1
			glow.scale = Vector2.ONE * lerpf(0.18, 0.60 * boost, ease_out)
			glow.modulate = Color(1.0, 1.0, 1.0, clampf((1.0 - t * 0.92) * (1.15 if final_break else 0.95), 0.0, 1.0))

			# 3) Crossed sweeping flame-silk ribbon arcs tearing outward on impact
			var arc_fade := clampf(1.0 - t * 1.35, 0.0, 1.0)
			var arc_a := _vanish_arc_a[i]
			arc_a.visible = arc_fade > 0.02
			arc_a.rotation = -0.45 + t * 0.85
			arc_a.scale = Vector2(lerpf(0.24, 0.58 * boost, ease_out), lerpf(0.32, 0.14, t))
			arc_a.modulate = Color(1.0, 1.0, 1.0, arc_fade * 0.92)

			var arc_b := _vanish_arc_b[i]
			arc_b.visible = arc_fade > 0.02
			arc_b.rotation = 0.48 - t * 0.92
			arc_b.scale = Vector2(lerpf(0.22, 0.54 * boost, ease_out), -lerpf(0.30, 0.12, t))
			arc_b.modulate = Color(1.0, 1.0, 1.0, arc_fade * 0.84)

			# 4) Ghost burning talisman paper: kicks upward, curls inward, ignites bright -> charred ember -> dissolves!
			var paper_t := clampf(t / 0.72, 0.0, 1.0)
			var curl_pivot := _vanish_paper_curl_pivots[i]
			var ghost := _vanish_paper_ghosts[i]
			if paper_t < 1.0:
				curl_pivot.visible = true
				curl_pivot.position = Vector2(hit_dir * 26.0 * ease_out, -32.0 * ease_out)
				curl_pivot.rotation = base_tilt + (hit_dir * 0.55 + (0.28 if i % 2 == 0 else -0.28)) * ease_out
				ghost.visible = true
				var tex := ghost.texture
				var tex_sz := tex.get_size() if tex != null else tal_size
				var sx := (tal_size.x / maxf(1.0, tex_sz.x)) * lerpf(1.12, 0.14, pow(paper_t, 1.25))
				var sy := (tal_size.y / maxf(1.0, tex_sz.y)) * lerpf(1.08, 1.32, paper_t) * (1.0 - paper_t * 0.45)
				ghost.scale = Vector2(sx, sy)
				# Color ramp: white-gold flash -> fiery orange-red -> charred crimson fade
				var col: Color
				if paper_t < 0.25:
					col = Color(1.6, 1.45, 1.15, 1.0).lerp(Color(1.35, 0.62, 0.24, 0.96), paper_t / 0.25)
				else:
					var u := (paper_t - 0.25) / 0.75
					var ember_c := Color(1.0, 0.22, 0.18, 0.85) if enraged else Color(1.15, 0.34, 0.14, 0.88)
					col = ember_c.lerp(Color(0.28, 0.05, 0.04, 0.0), pow(u, 1.1))
				ghost.modulate = col
			else:
				curl_pivot.visible = false
				ghost.visible = false

			# 5) Trigger one-shot burning-paper cinder GPUParticles2D burst once per hit ID
			if not _vanish_triggered_ids.has(fid):
				_vanish_triggered_ids[fid] = true
				burst.position = pos
				burst.amount = 34 if final_break else 24
				burst.emitting = false
				burst.restart()
				burst.emitting = true
		else:
			pivot.visible = false

	# Prune expired trigger IDs so dictionary never grows unbounded
	for old_id in _vanish_triggered_ids.keys():
		if not live_ids.has(old_id):
			_vanish_triggered_ids.erase(old_id)


func sync_state(context: Dictionary, shake: Vector2) -> void:
	if _paint == null:
		return
	var data: Dictionary = context.get("stage5_danhong", {})
	var enabled := str(context.get("stage_boss_variant", "")) == "danhong" and bool(context.get("ball_active", false)) and not bool(context.get("waiting_for_serve", false))
	if not enabled:
		tear_down(false)
		return
	process_mode = Node.PROCESS_MODE_INHERIT
	position = context.get("game_offset", Vector2.ZERO)
	scale = Vector2.ONE * maxf(0.001, float(context.get("render_scale", 1.0)))
	_apply_field_size(field_size(context))
	_refresh_textures()
	var clock := float(data.get("clock_sec", 0.0))
	var enraged := bool(data.get("enraged_active", context.get("enraged_boss_active", false)))
	_sync_shader_preset(enraged, clock)
	_sync_talismans(data, shake, clock, enraged)
	_sync_vanish_bursts(data, shake, enraged)
	_paint.state = data
	_paint.shake = shake
	visible = not (data.get("talismans", []) as Array).is_empty() or not (data.get("fires", []) as Array).is_empty() or not (data.get("break_flashes", []) as Array).is_empty()
	if visible:
		_paint.queue_redraw()


func tear_down(_free_node: bool = false) -> void:
	hide()
	process_mode = Node.PROCESS_MODE_DISABLED
	_barrier_was_active = false
	_barrier_env = 0.0
	if _barrier_tween != null and _barrier_tween.is_valid():
		_barrier_tween.kill()
	_vanish_triggered_ids.clear()
	for sp in _rope_links:
		if is_instance_valid(sp):
			sp.visible = false
	for pivot in _talisman_pivots:
		if is_instance_valid(pivot):
			pivot.visible = false
	for amb in _talisman_ambient_particles:
		if is_instance_valid(amb):
			amb.emitting = false
	for pivot in _vanish_pivots:
		if is_instance_valid(pivot):
			pivot.visible = false
	for burst in _vanish_cinder_bursts:
		if is_instance_valid(burst):
			burst.emitting = false
	if _paint != null:
		_paint.state = {}
		_paint.queue_redraw()


func get_debug_state() -> Dictionary:
	return {
		"clip_contents": _clip != null and _clip.clip_contents,
		"state_empty": _paint == null or _paint.state.is_empty(),
	}
