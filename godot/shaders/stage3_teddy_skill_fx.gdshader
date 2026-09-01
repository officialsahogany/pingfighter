shader_type canvas_item;
render_mode blend_mix;

// 포웅귀(teddy_bear) 스킬 FX "플러시(솜)" 실체 셰이더. 절차 베이크 텍스처 조각
// (stage3_poungui_fx_texture_cache.gd)에 젤리 흔들림·림라이트·그늘을 입혀 솜과
// 봉제 발이 살아 움직이게 한다. 빛/발광은 ADD 셰이더(stage3_poungui_spirit_glow)가
// 맡고, 이 셰이더는 실체(MIX)만 맡는다.
//
// GRT-045/046: detached 호스트의 Sprite2D는 플레이필드 draw_set_transform을 물려받지
// 않으므로 화면 픽셀 기준 fragment clip을 내장한다(호스트가 프레임버퍼 px로 변환해
// 업로드; 기본은 비활성).

uniform float effect_phase = 0.0;
uniform float energy : hint_range(0.0, 1.5) = 1.0;
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
uniform float wobble_strength : hint_range(0.0, 0.08) = 0.022;
uniform float wobble_speed = 3.0;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.55;
uniform float shade_strength : hint_range(0.0, 1.0) = 0.55;
uniform float pulse_amp : hint_range(0.0, 0.3) = 0.05;
uniform vec2 light_dir = vec2(-0.6, -0.8);
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 shade_color : source_color = vec4(0.86, 0.56, 0.66, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.96, 0.92, 1.0);

uniform bool screen_clip_enabled = false;
uniform vec2 screen_clip_min_px = vec2(-100000.0);
uniform vec2 screen_clip_max_px = vec2(100000.0);
uniform float screen_clip_feather_px = 0.0;

varying vec4 v_modulate;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(
			dot(hash22(i + vec2(0.0, 0.0)), f - vec2(0.0, 0.0)),
			dot(hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)),
			u.x
		),
		mix(
			dot(hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)),
			dot(hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)),
			u.x
		),
		u.y
	);
}

void vertex() {
	v_modulate = COLOR;
}

void fragment() {
	vec2 screen_px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	if (screen_clip_enabled && (
		screen_px.x < screen_clip_min_px.x
		|| screen_px.y < screen_clip_min_px.y
		|| screen_px.x >= screen_clip_max_px.x
		|| screen_px.y >= screen_clip_max_px.y
	)) {
		discard;
	}
	float clip_fade = 1.0;
	if (screen_clip_enabled && screen_clip_feather_px > 0.5) {
		vec2 lo = screen_px - screen_clip_min_px;
		vec2 hi = screen_clip_max_px - screen_px;
		float edge = min(min(lo.x, lo.y), min(hi.x, hi.y));
		float t = clamp(edge / screen_clip_feather_px, 0.0, 1.0);
		clip_fade = t * t * (3.0 - 2.0 * t);
	}

	float t = effect_phase * wobble_speed;
	float detail = max(0.25, detail_scale);
	vec2 wobble = vec2(
		vnoise(UV * 3.0 * detail + vec2(t * 0.37, 0.0)),
		vnoise(UV * 3.0 * detail + vec2(0.0, t * 0.41))
	);
	vec2 duv = clamp(UV + wobble * wobble_strength * energy, vec2(0.0), vec2(1.0));
	vec4 piece = texture(TEXTURE, duv);

	vec2 light = normalize(light_dir);
	float lit_alpha = texture(TEXTURE, clamp(duv + light * 0.06, vec2(0.0), vec2(1.0))).a;
	float dark_alpha = texture(TEXTURE, clamp(duv - light * 0.08, vec2(0.0), vec2(1.0))).a;
	float rim = clamp((piece.a - lit_alpha) * 2.2, 0.0, 1.0) * rim_strength;
	float shade = clamp((piece.a - dark_alpha) * 1.6, 0.0, 1.0) * shade_strength;

	vec3 col = piece.rgb * tint.rgb;
	col = mix(col, col * shade_color.rgb, shade);
	col += rim_color.rgb * rim * piece.a;
	float pulse = 1.0 + pulse_amp * energy * sin(t * 2.0);
	col *= pulse;

	COLOR = vec4(col * v_modulate.rgb, piece.a * envelope * clip_fade * v_modulate.a);
}
