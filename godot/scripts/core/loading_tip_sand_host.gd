extends Node2D

# 로딩 화면 도움말 전환 연출: 글자가 모래알로 흩날려 사라지고, 다음 도움말이
# 모래알이 모여들며 다시 맺힌다 (사용자 요청 2026-09-14).
#
# 파이프라인
#   1. 도움말 한 줄을 오프스크린 SubViewport 에 그대로 굽는다 (레이아웃은
#      LoadingCameoCatalog.resolve_tip_layout 과 동일 → 정착한 알갱이와 선명
#      글자가 같은 픽셀에 놓인다).
#   2. 격자 MultiMesh (알갱이 1개 = 격자 셀 1개, 부트 프리웜 1회 빌드) 를
#      정점 셰이더가 움직인다. 각 알갱이는 INSTANCE_ID 로 자기 홈 셀과 난수를
#      구하고, 홈 텍셀의 커버리지로 색·알파를 정한다. 빈 셀은 정점을 한 점으로
#      접어 래스터 비용 0.
#   3. 매 프레임 CPU 는 진행도 유니폼과 가시성만 갱신한다. 셀 스캔·버퍼 재빌드·
#      텍스처 생성은 드로우 경로에 없다.
#
# 시계: 렌더러의 로딩-가시 경과시간과 회전 주기 P 만 받는다. 경계 B = kP 마다
#   [B-OUT_LEAD, B-OUT_LEAD+OUT_DURATION)  옛 도움말이 왼→오 순으로 날려간다
#   [B-IN_LEAD,  B+IN_TAIL)                새 도움말이 왼쪽 아래에서 흘러와 맺힌다
# 로딩 중 도움말 글자는 이 호스트의 구운 텍스처 한 장으로만 그린다. 셸의
# draw_string 선명 글자와 교체(크로스페이드)하면 창 배율·서브픽셀 차이로 정착
# 직후 글자가 살짝 밀리며 한 번 더 그려지는 듯 깜빡인다(사용자 실플레이 2026-09-14).
# 그래서 prepare_frame() 은 셸에 알파 0 을 돌려주고(호스트 부재 시에만 셸이 그림),
# 굽기는 프레임버퍼 해상도로 하고 물리 픽셀에 스냅해 선명도를 맞춘다.

const LoadingCameoCatalog := preload("res://scripts/core/loading_cameo_catalog.gd")

const HOST_NAME := "LoadingTipSandHost"
# 셸 캔버스(선명 글자) 위, 먹 연기(2850)·카메오(3000) 아래.
const HOST_Z_INDEX := 2800
const SET_COUNT := 2

# 전환 타이밍 (초). 회전 주기보다 충분히 짧아야 한다 (씰이 봉인).
const OUT_LEAD := 1.05
const OUT_DURATION := 0.9
const IN_LEAD := 0.25
const IN_TAIL := 0.95
const IN_TOTAL := IN_LEAD + IN_TAIL
# 굽기 배율(프레임버퍼 px / 캔버스 단위) 허용 범위. 창이 극단적으로 작거나 커도
# 뷰포트 크기가 폭주하지 않게 한다.
const BAKE_SCALE_MIN := 0.25
const BAKE_SCALE_MAX := 4.0
# 로딩이 열릴 때 첫 도움말도 모래에서 맺힌다.
const FORM_ON_OPEN := true

# 격자 (참조 1280x720 단위). 도움말 띠 최대 폭을 덮고, 라벨 폰트(20) 의
# 어센트/디센트를 포함한다. 뷰 배율은 노드 scale 로 흡수하므로 버퍼는 뷰 크기와
# 무관하게 한 번만 만든다.
const CELL_REF_SIZE := 1.6
const GRID_COLS := 750
const GRID_ROWS := 23
const GRID_REF_WIDTH := GRID_COLS * CELL_REF_SIZE
const GRID_REF_HEIGHT := GRID_ROWS * CELL_REF_SIZE
const GRID_REF_ASCENT := 26.0
const GRID_INSTANCE_COUNT := GRID_COLS * GRID_ROWS
const TRANSFORM_2D_FLOATS := 8

const MODE_OUT := 0.0
const MODE_IN := 1.0

const GRAIN_SHADER := """
shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform sampler2D text_tex : filter_linear, repeat_disable;
uniform int grid_cols = 1;
uniform float cell_size = 1.6;
uniform vec2 grid_size = vec2(1200.0, 36.0);
uniform float progress = 0.0;
uniform float mode = 0.0;
uniform float text_width_frac = 1.0;
uniform float layer_alpha = 1.0;
uniform float travel = 150.0;
uniform float grain_scale = 1.1;
uniform float halo_scale = 3.0;
// 들어올 때 출발점이 화면 왼쪽 밖으로 나가지 않도록 하는 로컬 x 하한 (참조 단위).
uniform float min_local_x = -10000.0;
uniform vec3 sand_tint : source_color = vec3(1.0, 0.86, 0.58);

varying vec4 v_color;
varying float v_core;
varying float v_halo;

uint pcg_hash(uint v) {
	uint state = v * 747796405u + 2891336453u;
	uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
	return (word >> 22u) ^ word;
}

float hash01(uint id, uint salt) {
	return float(pcg_hash(id + salt * 2654435769u) & 16777215u) / 16777215.0;
}

void vertex() {
	int cols = max(grid_cols, 1);
	int idx = INSTANCE_ID;
	uint id = uint(idx);
	vec2 cell = vec2(float(idx % cols), float(idx / cols));
	vec2 home = (cell + vec2(0.5)) * cell_size;
	vec2 uv = home / grid_size;
	vec2 q = vec2(cell_size * 0.25) / grid_size;
	vec4 c = textureLod(text_tex, uv + vec2(-q.x, -q.y), 0.0)
		+ textureLod(text_tex, uv + vec2(q.x, -q.y), 0.0)
		+ textureLod(text_tex, uv + vec2(-q.x, q.y), 0.0)
		+ textureLod(text_tex, uv + vec2(q.x, q.y), 0.0);
	c *= 0.25;
	float coverage = c.a;
	if (coverage < 0.02) {
		VERTEX = home;
		v_color = vec4(0.0);
		v_core = 0.0;
		v_halo = 0.0;
	} else {
		// 투명 배경 뷰포트는 프리멀티플라이 색을 담는다: 커버리지로 되돌린다.
		vec3 base_rgb = c.rgb / max(c.a, 0.001);
		float r0 = hash01(id, 1u);
		float r1 = hash01(id, 2u);
		float r2 = hash01(id, 3u);
		float r3 = hash01(id, 4u);
		// 문장 왼쪽부터 순서대로 (읽는 방향) + 알갱이별 지터.
		float u_text = clamp(uv.x / max(text_width_frac, 0.001), 0.0, 1.0);
		float delay = u_text * 0.50 + r0 * 0.25;
		float flight = 0.16 + r1 * 0.09;
		float lp = clamp((progress - delay) / flight, 0.0, 1.0);
		float outgoing = 1.0 - step(0.5, mode);
		// k = 홈에서 얼마나 떨어져 있나 (0 = 제자리). 나갈 땐 가속, 들어올 땐 감속.
		float k = mix(1.0 - lp, lp, outgoing);
		float ke = k * k * (3.0 - 2.0 * k);
		float d = k * k;
		float dist = travel * (0.55 + r2 * 0.9);
		vec2 dir = normalize(vec2(1.0, -0.18 + 0.30 * (r3 - 0.5)));
		// 나갈 땐 바람(오른쪽 위)으로 날려가고, 들어올 땐 바람 위쪽(왼쪽 위)에서
		// 실려 와 내려앉는다. 유입 출발점은 화면 왼쪽 가장자리 안으로 붙든다.
		vec2 flow_out = dir * dist * d;
		vec2 flow_in = vec2(-0.55 * dir.x, -0.28 - 0.22 * r3) * dist * d;
		flow_in.x = max(flow_in.x, min_local_x - home.x);
		vec2 flow = mix(flow_in, flow_out, outgoing);
		float wob = k * (1.0 - k) * 4.0;
		vec2 swirl = vec2(
			sin(k * 6.2831 * (0.8 + r1 * 0.7) + r0 * 6.2831),
			cos(k * 6.2831 * (0.6 + r2 * 0.6) + r3 * 6.2831)
		) * (10.0 + 8.0 * r0) * wob;
		float lift = -14.0 * sin(k * 3.14159) * (0.5 + r1);
		vec2 offset = flow + swirl + vec2(0.0, lift);
		// 홈에서 실제로 떨어진 뒤에만 알갱이가 보인다 (k = 홈 거리 인자). 글자 셀
		// 마스크는 같은 문턱의 보수(1 - away)라, 알갱이가 글자 위에 겹쳐 획이 굵어
		// 보이는 순간이 없다. 홈 근처에선 코어를 획 굵기까지 줄인다.
		float away = smoothstep(0.035, 0.10, k);
		float base = cell_size * grain_scale * (0.8 + 0.4 * r2);
		float size = base * mix(1.0, 0.72, ke) * mix(0.6, 1.0, smoothstep(0.03, 0.2, k));
		float quad = size * halo_scale;
		VERTEX = home + offset + VERTEX * quad;
		float a_out = 1.0 - smoothstep(0.55, 1.0, lp);
		float a_in = smoothstep(0.0, 0.30, lp);
		float alpha = coverage * mix(a_in, a_out, outgoing) * away * layer_alpha;
		vec3 rgb = base_rgb * (0.86 + 0.28 * r3) * (1.0 + 0.25 * wob);
		rgb = mix(rgb, sand_tint * (0.9 + 0.4 * r1), 0.35 * wob);
		v_color = vec4(rgb, alpha);
		v_core = 1.0 / halo_scale;
		v_halo = 0.30 * wob + 0.05;
	}
}

void fragment() {
	vec2 p = (UV - vec2(0.5)) * 2.0;
	float dd = length(p);
	float core = 1.0 - smoothstep(v_core * 0.72, v_core * 1.05, dd);
	float halo = pow(max(1.0 - dd, 0.0), 2.4) * v_halo;
	float a = max(core, halo) * v_color.a;
	COLOR = vec4(v_color.rgb, a);
}
"""

# 구운 글자 층: 알갱이와 같은 셀 해시·같은 지연으로 셀 단위 침식(나감)/복원(들어옴).
# 투명 뷰포트 텍스처는 프리멀티플라이라 premul 블렌드로 그린다.
const TEXT_MASK_SHADER := """
shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

uniform int grid_cols = 1;
uniform float cell_size = 1.6;
uniform vec2 grid_size = vec2(1200.0, 36.0);
uniform float progress = 0.0;
uniform float mode = 0.0;
uniform float text_width_frac = 1.0;
uniform float layer_alpha = 1.0;

uint pcg_hash(uint v) {
	uint state = v * 747796405u + 2891336453u;
	uint word = ((state >> ((state >> 28u) + 4u)) ^ state) * 277803737u;
	return (word >> 22u) ^ word;
}

float hash01(uint id, uint salt) {
	return float(pcg_hash(id + salt * 2654435769u) & 16777215u) / 16777215.0;
}

void fragment() {
	int cols = max(grid_cols, 1);
	vec2 ref_pos = UV * grid_size;
	ivec2 cell = ivec2(floor(ref_pos / cell_size));
	int idx = cell.y * cols + cell.x;
	uint id = uint(max(idx, 0));
	float r0 = hash01(id, 1u);
	float r1 = hash01(id, 2u);
	float u_text = clamp(((float(cell.x) + 0.5) * cell_size / grid_size.x) / max(text_width_frac, 0.001), 0.0, 1.0);
	float delay = u_text * 0.50 + r0 * 0.25;
	float flight = 0.16 + r1 * 0.09;
	float lp = clamp((progress - delay) / flight, 0.0, 1.0);
	float outgoing = 1.0 - step(0.5, mode);
	// k = 그 셀 알갱이의 홈 거리 인자 (알갱이 셰이더와 동일). 셀은 알갱이가 떠난
	// 거리에서 사라지고, 같은 거리로 돌아왔을 때 나타난다.
	float k = mix(1.0 - lp, lp, outgoing);
	float mask = (1.0 - smoothstep(0.035, 0.10, k)) * layer_alpha;
	vec4 tex = texture(TEXTURE, UV);
	COLOR = vec4(tex.rgb * mask, tex.a * mask);
}
"""


class TipGlyphSurface:
	extends Node2D

	var layout: Dictionary = {}
	var origin := Vector2.ZERO

	func _draw() -> void:
		LoadingCameoCatalog.draw_tip_layout(self, layout, 1.0, origin)


static var _grain_shader: Shader = null
static var _text_mask_shader: Shader = null
static var _grain_mesh: ArrayMesh = null
static var _grain_multimesh: MultiMesh = null

var _viewports: Array[SubViewport] = []
var _surfaces: Array[TipGlyphSurface] = []
var _grain_nodes: Array[MultiMeshInstance2D] = []
var _materials: Array[ShaderMaterial] = []
var _text_layers: Array[Sprite2D] = []
var _text_materials: Array[ShaderMaterial] = []
# 세트별 굽기 키 "문구|뷰크기|굽기배율": 하나라도 바뀌면 다시 굽는다.
var _rendered_key: Array[String] = ["", ""]
var _rendered_text: Array[String] = ["", ""]
var _rendered_origin: Array[Vector2] = [Vector2.ZERO, Vector2.ZERO]
var _text_render_count := 0
var _bake_scale := 1.0
var _phase: Dictionary = {}
var _text_alpha := 1.0
var _current_text := ""
var _next_text := ""
var _font: Font = null


static func prewarm_assets() -> void:
	_get_grain_shader()
	_get_text_mask_shader()
	_get_grain_mesh()
	_get_grain_multimesh()


static func get_grid_dimensions() -> Vector2i:
	return Vector2i(GRID_COLS, GRID_ROWS)


func _init() -> void:
	name = HOST_NAME
	z_as_relative = false
	z_index = HOST_Z_INDEX
	# 렌더러 시계로만 움직이는 정적 오버레이: 전역 물리 보간 스폰-글라이드 차단.
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	set_process(false)
	set_physics_process(false)


# 프레임 시작: 시계로 위상을 정하고 셸이 그릴 선명 글자 알파를 돌려준다.
# 트리 안이면 글자는 이 호스트가 그리므로 0, 트리 밖(뷰포트 텍스처 불가)이면 1.
# next_text 가 비었거나 current_text 와 같으면 전환할 상대가 없다 (고정 문구,
# 도움말이 하나뿐인 회전) → 알갱이 없이 구운 글자만 그대로.
func prepare_frame(elapsed_seconds: float, period_seconds: float, current_text: String, next_text: String) -> float:
	_current_text = current_text
	_next_text = next_text
	_phase = resolve_phase(elapsed_seconds, period_seconds, next_text != "" and next_text != current_text)
	_text_alpha = 0.0 if is_inside_tree() else 1.0
	return _text_alpha


func get_text_alpha() -> float:
	return _text_alpha


# 부트/로딩 준비 단계에서 글자 뷰포트·알갱이 노드를 미리 만든다. 첫 로딩
# 프레임은 유니폼 갱신과 글자 굽기만 하고 노드 생성은 하지 않는다 (GRT-003).
func prewarm_nodes() -> void:
	_ensure_nodes()


# 순수 위상 함수 (씰 대상). 반환:
#   slot_index      현재 회전 슬롯 k
#   out_progress    옛 글자 흩날림 0..1 (-1 = 비활성)
#   in_progress     새 글자 맺힘 0..1 (-1 = 비활성)
#   in_is_current   맺히는 쪽이 현재 슬롯 글자인가 (false 면 다음 슬롯 글자)
# 두 진행도가 모두 -1 이면 정착 상태: 현재 글자를 마스크 없이 그대로 보인다.
static func resolve_phase(elapsed_seconds: float, period_seconds: float, has_transition: bool) -> Dictionary:
	var result := {
		"slot_index": 0,
		"out_progress": -1.0,
		"in_progress": -1.0,
		"in_is_current": true,
	}
	if period_seconds <= OUT_LEAD + IN_TAIL:
		return result
	var elapsed := maxf(0.0, elapsed_seconds)
	var slot_index := int(floor(elapsed / period_seconds))
	var phase_time := elapsed - float(slot_index) * period_seconds
	result["slot_index"] = slot_index
	if has_transition and phase_time >= period_seconds - OUT_LEAD:
		result["out_progress"] = clampf((phase_time - (period_seconds - OUT_LEAD)) / OUT_DURATION, 0.0, 1.0)
	if has_transition and phase_time >= period_seconds - IN_LEAD:
		result["in_progress"] = clampf((phase_time - (period_seconds - IN_LEAD)) / IN_TOTAL, 0.0, 1.0)
		result["in_is_current"] = false
	elif slot_index == 0 and phase_time < IN_TOTAL:
		if FORM_ON_OPEN:
			result["in_progress"] = clampf(phase_time / IN_TOTAL, 0.0, 1.0)
			result["in_is_current"] = true
	elif has_transition and phase_time < IN_TAIL:
		result["in_progress"] = clampf((phase_time + IN_LEAD) / IN_TOTAL, 0.0, 1.0)
		result["in_is_current"] = true
	return result


# 프레임 본체: 필요한 글자 텍스처를 굽고 (문구/뷰 크기/굽기 배율이 바뀐 세트만),
# 글자 층과 알갱이 층의 유니폼·가시성을 갱신한다. current_layout 은 셸이 방금
# 계산한 레이아웃 (draw_minimal_chrome 반환값; 셸은 알파 0 이라 그리지 않았다).
func show_loading(view_size: Vector2, font: Font, current_layout: Dictionary, fade_alpha: float = 1.0) -> void:
	_font = font
	if _phase.is_empty() or current_layout.is_empty():
		visible = false
		return
	_ensure_nodes()
	_bake_scale = _resolve_bake_scale()
	var slot_index := int(_phase.get("slot_index", 0))
	var current_set := slot_index % SET_COUNT
	var next_set := (slot_index + 1) % SET_COUNT
	var out_progress := float(_phase.get("out_progress", -1.0))
	var in_progress := float(_phase.get("in_progress", -1.0))
	var in_is_current := bool(_phase.get("in_is_current", true))
	var any_visible := false
	var layer_alpha := clampf(fade_alpha, 0.0, 1.0)
	for set_index in range(SET_COUNT):
		_grain_nodes[set_index].visible = false
		_text_layers[set_index].visible = false
	if out_progress >= 0.0:
		_ensure_text_rendered(current_set, current_layout, view_size)
		# 옛 글자: 셀 단위로 침식되며 알갱이가 그 자리를 떠난다.
		_apply_set(current_set, current_layout, MODE_OUT, out_progress, layer_alpha, layer_alpha)
		any_visible = true
	if in_progress >= 0.0:
		if in_is_current:
			_ensure_text_rendered(current_set, current_layout, view_size)
			# 새 글자: 내려앉은 셀부터 구운 글자가 드러난다.
			_apply_set(current_set, current_layout, MODE_IN, in_progress, layer_alpha, layer_alpha)
		else:
			var next_layout := _resolve_next_layout(view_size)
			if not next_layout.is_empty():
				_ensure_text_rendered(next_set, next_layout, view_size)
				_apply_set(next_set, next_layout, MODE_IN, in_progress, layer_alpha, layer_alpha)
		any_visible = true
	elif out_progress < 0.0:
		# 정착: 현재 글자를 마스크 없이(모든 셀 도착) 그대로 보이고 알갱이는 끈다.
		_ensure_text_rendered(current_set, current_layout, view_size)
		_apply_set(current_set, current_layout, MODE_IN, 1.0, 0.0, layer_alpha)
		any_visible = true
	visible = any_visible


func hide_loading() -> void:
	visible = false
	_phase = {}
	_text_alpha = 1.0
	_current_text = ""
	_next_text = ""
	_rendered_key = ["", ""]
	_rendered_text = ["", ""]
	_rendered_origin = [Vector2.ZERO, Vector2.ZERO]
	for node in _grain_nodes:
		if node != null and is_instance_valid(node):
			node.visible = false
	for layer in _text_layers:
		if layer != null and is_instance_valid(layer):
			layer.visible = false


func tear_down() -> void:
	hide_loading()
	for material in _materials:
		if material != null:
			material.set_shader_parameter("text_tex", null)
	for node in _grain_nodes:
		if node != null and is_instance_valid(node):
			node.material = null
			node.multimesh = null
	for layer in _text_layers:
		if layer != null and is_instance_valid(layer):
			layer.material = null
			layer.texture = null
	_grain_nodes.clear()
	_materials.clear()
	_text_layers.clear()
	_text_materials.clear()
	_surfaces.clear()
	_viewports.clear()
	_font = null


func get_debug_state() -> Dictionary:
	var visible_sets: Array[int] = []
	var modes: Array[float] = []
	var progresses: Array[float] = []
	for set_index in range(_grain_nodes.size()):
		var node := _grain_nodes[set_index]
		if node != null and is_instance_valid(node) and node.visible:
			visible_sets.append(set_index)
		var material := _materials[set_index] if set_index < _materials.size() else null
		modes.append(_shader_float(material, "mode"))
		progresses.append(_shader_float(material, "progress"))
	return {
		"visible": visible,
		"text_alpha": _text_alpha,
		"phase": _phase.duplicate(),
		"visible_sets": visible_sets,
		"modes": modes,
		"progresses": progresses,
		"rendered_text": _rendered_text.duplicate(),
		"rendered_origin": _rendered_origin.duplicate(),
		"bake_scale": _bake_scale,
		"viewport_sizes": [_viewports[0].size if _viewports.size() > 0 else Vector2i.ZERO, _viewports[1].size if _viewports.size() > 1 else Vector2i.ZERO],
		"text_render_count": _text_render_count,
		"viewport_count": _viewports.size(),
		"grain_node_count": _grain_nodes.size(),
		"text_layer_count": _text_layers.size(),
		"visible_text_layers": _visible_indices(_text_layers),
		"text_layer_alphas": [
			_shader_float(_text_materials[0], "layer_alpha") if _text_materials.size() > 0 else -1.0,
			_shader_float(_text_materials[1], "layer_alpha") if _text_materials.size() > 1 else -1.0,
		],
		"instance_count": _grain_multimesh.instance_count if _grain_multimesh != null else 0,
		"physics_interpolation_off": physics_interpolation_mode == Node.PHYSICS_INTERPOLATION_MODE_OFF,
		"processing": is_processing() or is_physics_processing(),
	}


static func _visible_indices(nodes: Array) -> Array[int]:
	var result: Array[int] = []
	for index in range(nodes.size()):
		var node: Node = nodes[index]
		if node != null and is_instance_valid(node) and (node as CanvasItem).visible:
			result.append(index)
	return result


# Unset uniforms read back as null before the first show; report -1.
static func _shader_float(material: ShaderMaterial, key: String) -> float:
	if material == null:
		return -1.0
	var value: Variant = material.get_shader_parameter(key)
	return float(value) if value != null else -1.0


func _ensure_nodes() -> void:
	if _grain_nodes.size() == SET_COUNT:
		return
	var multimesh := _get_grain_multimesh()
	for set_index in range(SET_COUNT):
		var viewport := SubViewport.new()
		viewport.name = "TipGlyphViewport%d" % set_index
		viewport.transparent_bg = true
		viewport.disable_3d = true
		viewport.gui_disable_input = true
		viewport.handle_input_locally = false
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		viewport.render_target_clear_mode = SubViewport.CLEAR_MODE_ALWAYS
		viewport.size = Vector2i(4, 4)
		var surface := TipGlyphSurface.new()
		surface.name = "TipGlyphSurface"
		viewport.add_child(surface)
		add_child(viewport)
		var text_material := ShaderMaterial.new()
		text_material.shader = _get_text_mask_shader()
		text_material.set_shader_parameter("grid_cols", GRID_COLS)
		text_material.set_shader_parameter("cell_size", CELL_REF_SIZE)
		text_material.set_shader_parameter("grid_size", Vector2(GRID_REF_WIDTH, GRID_REF_HEIGHT))
		var text_layer := Sprite2D.new()
		text_layer.name = "TipSandText%d" % set_index
		text_layer.centered = false
		text_layer.texture = viewport.get_texture()
		text_layer.material = text_material
		text_layer.visible = false
		text_layer.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(text_layer)
		var material := ShaderMaterial.new()
		material.shader = _get_grain_shader()
		material.set_shader_parameter("grid_cols", GRID_COLS)
		material.set_shader_parameter("cell_size", CELL_REF_SIZE)
		material.set_shader_parameter("grid_size", Vector2(GRID_REF_WIDTH, GRID_REF_HEIGHT))
		material.set_shader_parameter("text_tex", viewport.get_texture())
		var grains := MultiMeshInstance2D.new()
		grains.name = "TipSandGrains%d" % set_index
		grains.multimesh = multimesh
		grains.material = material
		grains.visible = false
		grains.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		add_child(grains)
		_viewports.append(viewport)
		_surfaces.append(surface)
		_grain_nodes.append(grains)
		_materials.append(material)
		_text_layers.append(text_layer)
		_text_materials.append(text_material)


# 격자 사각형 (화면 좌표): 도움말 띠 왼쪽에서 시작해 참조 폭 × 뷰 배율만큼.
static func resolve_grid_rect(layout: Dictionary) -> Rect2:
	var view_scale := maxf(0.01, float(layout.get("view_scale", 1.0)))
	var origin := Vector2(
		floor(float(layout.get("band_left", 0.0))),
		floor(float(layout.get("baseline_y", 0.0)) - GRID_REF_ASCENT * view_scale)
	)
	return Rect2(origin, Vector2(GRID_REF_WIDTH, GRID_REF_HEIGHT) * view_scale)


# 캔버스 단위 → 프레임버퍼 픽셀 배율. 창이 2020x1246 이 아니면 stretch 가 캔버스를
# 키우거나 줄이므로, 그 배율로 구워야 메인 뷰포트의 오버샘플 글자와 같은 선명도다.
func _resolve_bake_scale() -> float:
	if not is_inside_tree():
		return 1.0
	var viewport := get_viewport()
	if viewport == null:
		return 1.0
	var xform: Transform2D = viewport.get_final_transform() * get_canvas_transform()
	var xform_scale := xform.get_scale()
	if xform_scale.x <= 0.0001 or xform_scale.y <= 0.0001:
		return 1.0
	return clampf(xform_scale.x, BAKE_SCALE_MIN, BAKE_SCALE_MAX)


# 격자 원점을 프레임버퍼 픽셀 격자에 스냅한 캔버스 좌표. 구운 텍셀이 물리 픽셀에
# 1:1 로 놓여 리샘플 번짐이 없다.
func _snap_origin_to_framebuffer(origin: Vector2) -> Vector2:
	if not is_inside_tree():
		return origin
	var viewport := get_viewport()
	if viewport == null:
		return origin
	var xform: Transform2D = viewport.get_final_transform() * get_canvas_transform()
	if xform.get_scale().x <= 0.0001 or xform.get_scale().y <= 0.0001:
		return origin
	var framebuffer_pos: Vector2 = xform * origin
	return xform.affine_inverse() * framebuffer_pos.round()


func _ensure_text_rendered(set_index: int, layout: Dictionary, view_size: Vector2) -> void:
	var text := str(layout.get("text", ""))
	var key := "%s|%s|%.4f" % [text, view_size, _bake_scale]
	if _rendered_key[set_index] == key:
		return
	_rendered_key[set_index] = key
	_rendered_text[set_index] = text
	_text_render_count += 1
	var rect := resolve_grid_rect(layout)
	var origin := _snap_origin_to_framebuffer(rect.position)
	_rendered_origin[set_index] = origin
	var viewport := _viewports[set_index]
	viewport.size = Vector2i(
		maxi(4, int(ceil(rect.size.x * _bake_scale))),
		maxi(4, int(ceil(rect.size.y * _bake_scale)))
	)
	var surface := _surfaces[set_index]
	surface.layout = layout
	surface.origin = origin
	surface.scale = Vector2(_bake_scale, _bake_scale)
	surface.queue_redraw()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	# 텍스처가 실제로 덮는 캔버스 폭 (ceil 때문에 rect 보다 1px 미만 넓을 수 있다).
	var covered := Vector2(viewport.size) / _bake_scale
	var grains := _grain_nodes[set_index]
	grains.position = origin
	grains.scale = covered / Vector2(GRID_REF_WIDTH, GRID_REF_HEIGHT)
	var text_layer := _text_layers[set_index]
	text_layer.position = origin
	text_layer.scale = Vector2(1.0 / _bake_scale, 1.0 / _bake_scale)


# 한 세트의 알갱이 층 + 구운 글자 층 유니폼·가시성. grain_alpha 는 알갱이 층,
# text_alpha 는 구운 글자 층의 전체 알파.
func _apply_set(set_index: int, layout: Dictionary, mode: float, progress: float, grain_alpha: float, text_alpha: float) -> void:
	var rect := resolve_grid_rect(layout)
	var view_scale := maxf(0.01, float(layout.get("view_scale", 1.0)))
	var text_width := float(layout.get("text_end_x", rect.position.x)) - rect.position.x
	var text_width_frac := clampf(text_width / maxf(1.0, rect.size.x), 0.02, 1.0)
	var clamped_progress := clampf(progress, 0.0, 1.0)
	var material := _materials[set_index]
	material.set_shader_parameter("mode", mode)
	material.set_shader_parameter("progress", clamped_progress)
	material.set_shader_parameter("layer_alpha", clampf(grain_alpha, 0.0, 1.0))
	material.set_shader_parameter("text_width_frac", text_width_frac)
	material.set_shader_parameter("min_local_x", -rect.position.x / view_scale + 3.0)
	_grain_nodes[set_index].visible = grain_alpha > 0.001
	var text_material := _text_materials[set_index]
	text_material.set_shader_parameter("mode", mode)
	text_material.set_shader_parameter("progress", clamped_progress)
	text_material.set_shader_parameter("layer_alpha", clampf(text_alpha, 0.0, 1.0))
	text_material.set_shader_parameter("text_width_frac", text_width_frac)
	_text_layers[set_index].visible = text_alpha > 0.001


func _resolve_next_layout(view_size: Vector2) -> Dictionary:
	if _next_text == "" or _font == null:
		return {}
	return LoadingCameoCatalog.resolve_tip_layout(_font, view_size, _next_text)


static func _get_grain_shader() -> Shader:
	if _grain_shader == null:
		_grain_shader = Shader.new()
		_grain_shader.code = GRAIN_SHADER
	return _grain_shader


static func _get_text_mask_shader() -> Shader:
	if _text_mask_shader == null:
		_text_mask_shader = Shader.new()
		_text_mask_shader.code = TEXT_MASK_SHADER
	return _text_mask_shader


# 단위 사각형 (±0.5, UV 0..1). 정점 셰이더가 홈 + 오프셋 + VERTEX * 크기로 배치.
static func _get_grain_mesh() -> ArrayMesh:
	if _grain_mesh != null:
		return _grain_mesh
	var vertices := PackedVector2Array([
		Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5),
		Vector2(-0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5),
	])
	var uvs := PackedVector2Array([
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0),
		Vector2(0.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
	])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	_grain_mesh = ArrayMesh.new()
	_grain_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return _grain_mesh


# 모든 인스턴스가 항등 변환인 격자. 홈 좌표는 셰이더가 INSTANCE_ID 로 구하므로
# 버퍼 내용은 항등 블록의 반복뿐이다 → 배가시키며 채워 프리웜 비용을 로그로 줄인다.
static func _get_grain_multimesh() -> MultiMesh:
	if _grain_multimesh != null:
		return _grain_multimesh
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = false
	multimesh.use_custom_data = false
	multimesh.mesh = _get_grain_mesh()
	multimesh.instance_count = GRID_INSTANCE_COUNT
	var buffer := PackedFloat32Array([1.0, 0.0, 0.0, 0.0, 0.0, 1.0, 0.0, 0.0])
	var target_size := GRID_INSTANCE_COUNT * TRANSFORM_2D_FLOATS
	while buffer.size() * 2 <= target_size:
		buffer.append_array(buffer)
	if buffer.size() < target_size:
		buffer.append_array(buffer.slice(0, target_size - buffer.size()))
	multimesh.buffer = buffer
	_grain_multimesh = multimesh
	return _grain_multimesh
