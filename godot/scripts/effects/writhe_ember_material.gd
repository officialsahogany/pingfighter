extends Object
class_name WritheEmberMaterial

const SHADER_CODE := """
shader_type canvas_item;
render_mode blend_add, unshaded;

uniform float elapsed = 0.0;
uniform float intensity = 1.0;
uniform float distort_strength : hint_range(0.0, 0.15) = 0.055;
uniform float lateral_strength : hint_range(0.0, 0.15) = 0.045;
uniform float jitter_strength : hint_range(0.0, 0.04) = 0.014;
uniform float bolt_flow_speed = 4.5;
uniform float flicker_speed = 9.0;
uniform float pulse_speed = 1.6;
uniform float breath_amp = 0.18;
uniform vec4 hot_color : source_color = vec4(1.0, 0.40, 0.78, 1.0);
uniform vec4 ember_color : source_color = vec4(1.0, 0.74, 0.30, 1.0);
uniform vec4 amethyst_color : source_color = vec4(0.84, 0.52, 1.00, 1.0);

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

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int k = 0; k < 4; k++) {
		v += a * vnoise(p);
		p *= 2.0;
		a *= 0.5;
	}
	return v;
}

void fragment() {
	vec2 uv = UV;
	vec2 center = uv - vec2(0.5);
	float dist = length(center);
	vec2 radial = vec2(0.0, -1.0);
	if (dist > 0.001) {
		radial = center / dist;
	}
	vec2 perp = vec2(-radial.y, radial.x);
	float angle = atan(center.y, center.x);

	vec2 base = vec2(
		fbm(uv * 4.5 + vec2(elapsed * 0.65, 0.0)),
		fbm(uv * 4.5 + vec2(0.0, elapsed * 0.78))
	);
	float lat = fbm(vec2(dist * 14.0 + angle * 3.0, elapsed * 2.2));
	vec2 lat_offset = perp * (lat * 2.0 - 1.0) * lateral_strength;
	vec2 jit = vec2(
		vnoise(uv * 28.0 + vec2(elapsed * 7.0, 0.0)),
		vnoise(uv * 28.0 + vec2(0.0, elapsed * 8.4))
	);
	vec2 duv = uv + base * distort_strength + lat_offset + jit * jitter_strength;
	duv = clamp(duv, vec2(0.0), vec2(1.0));

	float chroma = 0.005 * (0.5 + 0.5 * sin(elapsed * 3.2));
	vec4 red_sample = texture(TEXTURE, clamp(duv + radial * chroma, vec2(0.0), vec2(1.0)));
	vec4 mid_sample = texture(TEXTURE, duv);
	vec4 blue_sample = texture(TEXTURE, clamp(duv - radial * chroma, vec2(0.0), vec2(1.0)));
	float r = red_sample.r;
	float g = mid_sample.g;
	float b = blue_sample.b;
	float a = mid_sample.a;
	vec3 col = vec3(r, g, b);
	float brightness = max(max(col.r, col.g), col.b);

	float fp = dist * 24.0 - elapsed * bolt_flow_speed;
	float flow = pow(sin(fp) * 0.5 + 0.5, 6.0);
	float flow2 = pow(sin(fp * 0.55 + 1.7) * 0.5 + 0.5, 8.0);

	float sector = floor(angle * 8.0 / 3.14159);
	float flick_rand = vnoise(vec2(sector, floor(elapsed * flicker_speed)));
	float flicker = step(0.55, flick_rand) * 0.6 + 0.4;

	float cmix = vnoise(vec2(elapsed * pulse_speed, dist * 6.0)) * 0.5 + 0.5;
	vec3 flick_col = mix(hot_color.rgb, ember_color.rgb, cmix);
	col = mix(col, flick_col * brightness, 0.50);
	col = mix(col, amethyst_color.rgb * brightness * 0.55, (1.0 - cmix) * 0.20);
	col += (flow * 0.55 + flow2 * 0.35) * brightness * flicker * ember_color.rgb;
	col += flow * 0.30 * brightness * vec3(1.0);

	float breath = 1.0 - breath_amp + breath_amp * sin(elapsed * 2.1);
	float clip_fade = 1.0;
	COLOR = vec4(col * intensity * COLOR.rgb, a * breath * COLOR.a * clip_fade);
}
"""

const SCREEN_CLIP_UNIFORMS := """
uniform bool screen_clip_enabled = false;
uniform vec2 screen_clip_min_px = vec2(-100000.0);
uniform vec2 screen_clip_max_px = vec2(100000.0);
uniform float screen_clip_feather_px = 0.0;
uniform float screen_clip_bottom_wave_amp_px = 0.0;
uniform float screen_clip_bottom_wave_period_px = 520.0;
"""

const SCREEN_CLIP_FRAGMENT_GUARD := """
	vec2 screen_px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	float screen_clip_bottom_offset = 0.0;
	if (screen_clip_bottom_wave_amp_px > 0.5) {
		float screen_clip_wave_phase = screen_px.x / max(screen_clip_bottom_wave_period_px, 1.0) * 6.28318530718;
		float screen_clip_wave_base = 0.5 + 0.5 * sin(
			screen_clip_wave_phase + 0.55 * sin(screen_clip_wave_phase * 0.43 + 1.7)
		);
		float screen_clip_wave_detail = 0.5 + 0.5 * sin(screen_clip_wave_phase * 1.73 + 4.1);
		float screen_clip_wave = clamp(screen_clip_wave_base * 0.78 + screen_clip_wave_detail * 0.22, 0.0, 1.0);
		screen_clip_bottom_offset = screen_clip_bottom_wave_amp_px * screen_clip_wave;
	}
	vec2 screen_clip_effective_max = screen_clip_max_px;
	screen_clip_effective_max.y -= screen_clip_bottom_offset;
	if (screen_clip_enabled && (
		screen_px.x < screen_clip_min_px.x
		|| screen_px.y < screen_clip_min_px.y
		|| screen_px.x >= screen_clip_effective_max.x
		|| screen_px.y >= screen_clip_effective_max.y
	)) {
		discard;
	}
	float screen_clip_edge_fade = 1.0;
	if (screen_clip_enabled && screen_clip_feather_px > 0.5) {
		vec2 clip_lo = screen_px - screen_clip_min_px;
		vec2 clip_hi = screen_clip_effective_max - screen_px;
		float clip_edge = min(min(clip_lo.x, clip_lo.y), min(clip_hi.x, clip_hi.y));
		float clip_t = clamp(clip_edge / screen_clip_feather_px, 0.0, 1.0);
		screen_clip_edge_fade = clip_t * clip_t * (3.0 - 2.0 * clip_t);
	}
"""

# 클립 변형에서 최종 알파에 feather를 곱하기 위한 앵커. SHADER_CODE 안의
# `float clip_fade = 1.0;` 한 줄만 교체하면 되도록 base 셰이더가 그 변수를
# 이미 들고 있다(base에서는 상수 1.0 → 컴파일러가 접는다).
const SCREEN_CLIP_FADE_ANCHOR := "float clip_fade = 1.0;"
const SCREEN_CLIP_FADE_BINDING := "float clip_fade = screen_clip_edge_fade;"

const PRESETS := {
	"chaos_cracks": {
		"distort_strength": 0.055,
		"lateral_strength": 0.045,
		"jitter_strength": 0.014,
		"bolt_flow_speed": 4.5,
		"flicker_speed": 9.0,
		"pulse_speed": 1.6,
		"breath_amp": 0.18,
		"hot_color": Color(1.0, 0.40, 0.78, 1.0),
		"ember_color": Color(1.0, 0.74, 0.30, 1.0),
		"amethyst_color": Color(0.84, 0.52, 1.00, 1.0),
	},
	"chaos_cracks_enraged": {
		"distort_strength": 0.080,
		"lateral_strength": 0.065,
		"jitter_strength": 0.022,
		"bolt_flow_speed": 6.0,
		"flicker_speed": 12.0,
		"pulse_speed": 2.4,
		"breath_amp": 0.28,
		"hot_color": Color(1.0, 0.40, 0.78, 1.0),
		"ember_color": Color(1.0, 0.74, 0.30, 1.0),
		"amethyst_color": Color(0.84, 0.52, 1.00, 1.0),
	},
	# 로딩 화면 먹연(墨煙) 아지랑이. jitter를 거의 죽이고 distort를 열어
	# 물속 잉크가 천천히 뒤틀리게 한다. 텍스처 RGB는 니어-화이트로 유지하고
	# 최종 청회 먹색은 호스트의 modulate가 만든다. 어두운 원본을 쓰면
	# brightness 게이트가 셰이더 기여를 조용히 없애므로 이 순서를 바꾸지 않는다.
	"hwangyeok_ink_haze": {
		"distort_strength": 0.075,
		"lateral_strength": 0.055,
		"jitter_strength": 0.004,
		"bolt_flow_speed": 0.35,
		"flicker_speed": 1.8,
		"pulse_speed": 0.42,
		"breath_amp": 0.20,
		"hot_color": Color(0.86, 0.88, 0.94, 1.0),
		"ember_color": Color(0.62, 0.66, 0.74, 1.0),
		"amethyst_color": Color(0.30, 0.34, 0.42, 1.0),
	},
	# 스매셔 플라즈마 3-피스 모듈러 VFX(EM v2 크래클, WIP 파괴 후 재저작):
	# 정체성=시안-백 전자기. 볼트 크리스프 유지를 위해 distort/breath는 낮게,
	# 감전 버즈는 flicker로 낸다. enraged=같은 셰이더의 별도 튜닝 테이블
	# (니어-화이트 코어, flow/flicker 상향), arc=flow 강+breath 약=흐르는
	# 필라멘트. 호스트(smasher_plasma_fx_host)가 enraged 플립 시 apply_preset
	# 으로 스왑한다.
	"smasher_plasma_orb": {
		"distort_strength": 0.040,
		"lateral_strength": 0.032,
		"jitter_strength": 0.016,
		"bolt_flow_speed": 3.6,
		"flicker_speed": 13.0,
		"pulse_speed": 1.7,
		"breath_amp": 0.10,
		"hot_color": Color(0.92, 1.0, 1.0, 1.0),
		"ember_color": Color(0.34, 0.78, 1.0, 1.0),
		"amethyst_color": Color(0.10, 0.28, 0.85, 1.0),
	},
	"smasher_plasma_orb_enraged": {
		"distort_strength": 0.052,
		"lateral_strength": 0.042,
		"jitter_strength": 0.022,
		"bolt_flow_speed": 5.4,
		"flicker_speed": 18.0,
		"pulse_speed": 2.5,
		"breath_amp": 0.14,
		"hot_color": Color(1.0, 1.0, 1.0, 1.0),
		"ember_color": Color(0.55, 0.90, 1.0, 1.0),
		"amethyst_color": Color(0.22, 0.45, 1.0, 1.0),
	},
	"smasher_plasma_arc": {
		"distort_strength": 0.034,
		"lateral_strength": 0.046,
		"jitter_strength": 0.018,
		"bolt_flow_speed": 6.5,
		"flicker_speed": 11.0,
		"pulse_speed": 1.4,
		"breath_amp": 0.06,
		"hot_color": Color(0.88, 1.0, 1.0, 1.0),
		"ember_color": Color(0.30, 0.72, 1.0, 1.0),
		"amethyst_color": Color(0.12, 0.30, 0.80, 1.0),
	},
	"smasher_plasma_arc_enraged": {
		"distort_strength": 0.044,
		"lateral_strength": 0.058,
		"jitter_strength": 0.024,
		"bolt_flow_speed": 9.0,
		"flicker_speed": 16.0,
		"pulse_speed": 2.2,
		"breath_amp": 0.08,
		"hot_color": Color(1.0, 1.0, 1.0, 1.0),
		"ember_color": Color(0.50, 0.86, 1.0, 1.0),
		"amethyst_color": Color(0.24, 0.48, 1.0, 1.0),
	},
	"meditation_mandala": {
		"distort_strength": 0.025,
		"lateral_strength": 0.020,
		"jitter_strength": 0.008,
		"bolt_flow_speed": 0.6,
		"flicker_speed": 4.0,
		"pulse_speed": 0.8,
		"breath_amp": 0.12,
		"hot_color": Color(1.0, 0.84, 0.42, 1.0),
		"ember_color": Color(1.0, 0.92, 0.62, 1.0),
		"amethyst_color": Color(0.65, 0.50, 0.85, 1.0),
	},
	# Plaza VR shop coin-pile trade affordance. Warm, soft, and slow so it reads
	# as a premium UI aura instead of a hard warning ring.
	"shop_coin_trade_aura": {
		"distort_strength": 0.022,
		"lateral_strength": 0.018,
		"jitter_strength": 0.007,
		"bolt_flow_speed": 0.7,
		"flicker_speed": 4.0,
		"pulse_speed": 0.9,
		"breath_amp": 0.12,
		"hot_color": Color(1.0, 0.86, 0.42, 1.0),
		"ember_color": Color(1.0, 0.92, 0.60, 1.0),
		"amethyst_color": Color(0.30, 0.85, 0.95, 1.0),
	},
	# Short click envelope for the same shop coin trade FX. Same shader family,
	# only stronger flow/flicker uniforms.
	"shop_coin_trade_burst": {
		"distort_strength": 0.036,
		"lateral_strength": 0.030,
		"jitter_strength": 0.012,
		"bolt_flow_speed": 2.2,
		"flicker_speed": 8.5,
		"pulse_speed": 1.8,
		"breath_amp": 0.18,
		"hot_color": Color(1.0, 0.94, 0.62, 1.0),
		"ember_color": Color(1.0, 0.72, 0.24, 1.0),
		"amethyst_color": Color(0.26, 0.95, 1.0, 1.0),
	},
	"magnetic_lattice": {
		"distort_strength": 0.045,
		"lateral_strength": 0.040,
		"jitter_strength": 0.018,
		"bolt_flow_speed": 1.8,
		"flicker_speed": 11.0,
		"pulse_speed": 2.5,
		"breath_amp": 0.22,
		"hot_color": Color(0.0, 1.0, 1.0, 1.0),
		"ember_color": Color(0.5, 0.7, 1.0, 1.0),
		"amethyst_color": Color(0.58, 0.44, 0.86, 1.0),
	},
	"magnetic_lattice_enraged": {
		"distort_strength": 0.065,
		"lateral_strength": 0.060,
		"jitter_strength": 0.022,
		"bolt_flow_speed": 2.7,
		"flicker_speed": 14.0,
		"pulse_speed": 3.5,
		"breath_amp": 0.30,
		"hot_color": Color(0.0, 1.0, 1.0, 1.0),
		"ember_color": Color(1.0, 0.45, 0.55, 1.0),
		"amethyst_color": Color(0.58, 0.44, 0.86, 1.0),
	},
	"magnetic_charge_glyph": {
		"distort_strength": 0.020,
		"lateral_strength": 0.018,
		"jitter_strength": 0.010,
		"bolt_flow_speed": 1.0,
		"flicker_speed": 7.0,
		"pulse_speed": 1.2,
		"breath_amp": 0.15,
		"hot_color": Color(0.5, 0.9, 1.0, 1.0),
		"ember_color": Color(0.3, 0.6, 1.0, 1.0),
		"amethyst_color": Color(0.58, 0.44, 0.86, 1.0),
	},
	"air_blade_charge_glyph": {
		"distort_strength": 0.030,
		"lateral_strength": 0.025,
		"jitter_strength": 0.008,
		"bolt_flow_speed": 1.2,
		"flicker_speed": 5.0,
		"pulse_speed": 1.0,
		"breath_amp": 0.14,
		"hot_color": Color(1.0, 1.0, 1.0, 1.0),
		"ember_color": Color(0.66, 0.90, 1.00, 1.0),
		"amethyst_color": Color(0.72, 1.00, 0.88, 1.0),
	},
	"ball_spawn_vortex": {
		"distort_strength": 0.035,
		"lateral_strength": 0.030,
		"jitter_strength": 0.012,
		"bolt_flow_speed": 2.2,
		"flicker_speed": 6.0,
		"pulse_speed": 1.8,
		"breath_amp": 0.20,
		"hot_color": Color(0.0, 1.0, 1.0, 1.0),
		"ember_color": Color(0.5, 0.85, 1.0, 1.0),
		"amethyst_color": Color(0.58, 0.44, 0.86, 1.0),
	},
	"ball_spawn_orbit_rings": {
		"distort_strength": 0.020,
		"lateral_strength": 0.015,
		"jitter_strength": 0.006,
		"bolt_flow_speed": 0.8,
		"flicker_speed": 4.0,
		"pulse_speed": 1.2,
		"breath_amp": 0.16,
		"hot_color": Color(0.85, 0.92, 1.0, 1.0),
		"ember_color": Color(0.95, 0.78, 0.95, 1.0),
		"amethyst_color": Color(0.65, 0.80, 0.95, 1.0),
	},
	"result_box_burst_common": {
		"distort_strength": 0.045,
		"lateral_strength": 0.038,
		"jitter_strength": 0.014,
		"bolt_flow_speed": 3.8,
		"flicker_speed": 10.0,
		"pulse_speed": 2.4,
		"breath_amp": 0.26,
		"hot_color": Color(0.40, 0.92, 1.00, 1.0),
		"ember_color": Color(1.00, 0.84, 0.42, 1.0),
		"amethyst_color": Color(0.66, 0.86, 1.00, 1.0),
	},
	"result_box_burst_mythic": {
		"distort_strength": 0.060,
		"lateral_strength": 0.052,
		"jitter_strength": 0.022,
		"bolt_flow_speed": 5.2,
		"flicker_speed": 13.0,
		"pulse_speed": 3.1,
		"breath_amp": 0.34,
		"hot_color": Color(1.00, 0.42, 0.92, 1.0),
		"ember_color": Color(1.00, 0.82, 0.30, 1.0),
		"amethyst_color": Color(0.92, 0.62, 1.00, 1.0),
	},
	# Compatibility ID retained for the defeat chance-gem route. The visible
	# palette is now Hwangyeokjeon jade ghost-light plus aged brass instead of
	# the legacy cyan portal language.
	"chance_gem_shatter_cyan": {
		"distort_strength": 0.110,
		"lateral_strength": 0.090,
		"jitter_strength": 0.035,
		"bolt_flow_speed": 7.0,
		"flicker_speed": 20.0,
		"pulse_speed": 4.0,
		"breath_amp": 0.40,
		"hot_color": Color(0.82, 1.00, 1.00, 1.0),
		"ember_color": Color(0.16, 0.42, 1.00, 1.0),
		"amethyst_color": Color(0.04, 0.14, 0.54, 1.0),
	},
	"hongryun_inferno_charge": {
		"distort_strength": 0.040,
		"lateral_strength": 0.030,
		"jitter_strength": 0.012,
		"bolt_flow_speed": 2.2,
		"flicker_speed": 7.0,
		"pulse_speed": 1.4,
		"breath_amp": 0.22,
		"hot_color": Color(1.00, 0.18, 0.12, 1.0),
		"ember_color": Color(1.00, 0.62, 0.20, 1.0),
		"amethyst_color": Color(0.42, 0.06, 0.10, 1.0),
	},
	"hongryun_inferno_charge_peak": {
		"distort_strength": 0.060,
		"lateral_strength": 0.048,
		"jitter_strength": 0.018,
		"bolt_flow_speed": 3.4,
		"flicker_speed": 10.0,
		"pulse_speed": 2.0,
		"breath_amp": 0.30,
		"hot_color": Color(1.00, 0.78, 0.42, 1.0),
		"ember_color": Color(1.00, 0.88, 0.38, 1.0),
		"amethyst_color": Color(0.52, 0.04, 0.08, 1.0),
	},
	"hongryun_inferno_dragon_ring": {
		"distort_strength": 0.020,
		"lateral_strength": 0.014,
		"jitter_strength": 0.006,
		"bolt_flow_speed": 1.2,
		"flicker_speed": 5.0,
		"pulse_speed": 1.0,
		"breath_amp": 0.16,
		"hot_color": Color(1.00, 0.55, 0.18, 1.0),
		"ember_color": Color(1.00, 0.80, 0.34, 1.0),
		"amethyst_color": Color(0.62, 0.10, 0.08, 1.0),
	},
	"hongryun_inferno_trail": {
		"distort_strength": 0.045,
		"lateral_strength": 0.038,
		"jitter_strength": 0.014,
		"bolt_flow_speed": 2.8,
		"flicker_speed": 9.0,
		"pulse_speed": 1.6,
		"breath_amp": 0.20,
		"hot_color": Color(1.00, 0.42, 0.18, 1.0),
		"ember_color": Color(1.00, 0.78, 0.30, 1.0),
		"amethyst_color": Color(0.55, 0.05, 0.05, 1.0),
	},
	"hongryun_inferno_burst": {
		"distort_strength": 0.075,
		"lateral_strength": 0.060,
		"jitter_strength": 0.025,
		"bolt_flow_speed": 5.5,
		"flicker_speed": 14.0,
		"pulse_speed": 3.0,
		"breath_amp": 0.0,
		"hot_color": Color(1.00, 0.95, 0.78, 1.0),
		"ember_color": Color(1.00, 0.62, 0.18, 1.0),
		"amethyst_color": Color(0.62, 0.08, 0.05, 1.0),
	},
	# Red Dragon lingpet "Dragon Breath" exhaled fire jet (the pour at the
	# dragon's mouth + the leading breath cone). Warmer / more golden than the
	# boss Hongryun inferno so the friendly companion's flame reads distinct:
	# orange hot core, golden ember licks, deep-red shadow. Lively forward flow.
	"red_dragon_breath_jet": {
		"distort_strength": 0.052,
		"lateral_strength": 0.042,
		"jitter_strength": 0.016,
		"bolt_flow_speed": 3.4,
		"flicker_speed": 9.5,
		"pulse_speed": 1.9,
		"breath_amp": 0.18,
		"hot_color": Color(1.00, 0.55, 0.12, 1.0),
		"ember_color": Color(1.00, 0.82, 0.32, 1.0),
		"amethyst_color": Color(0.70, 0.16, 0.04, 1.0),
	},
	# Lingering ground fire patch left where the breath embers die. Calmer,
	# embery, slower writhe so it reads as a sustained burning floor rather than
	# an active jet. Same shader, only uniforms differ.
	"red_dragon_breath_zone": {
		"distort_strength": 0.038,
		"lateral_strength": 0.030,
		"jitter_strength": 0.012,
		"bolt_flow_speed": 2.0,
		"flicker_speed": 6.5,
		"pulse_speed": 1.2,
		"breath_amp": 0.24,
		"hot_color": Color(1.00, 0.46, 0.10, 1.0),
		"ember_color": Color(1.00, 0.76, 0.28, 1.0),
		"amethyst_color": Color(0.55, 0.10, 0.04, 1.0),
	},
	# Smasher Drive cut-in: cyan/teal drive energy with a warm gold rim (only
	# color/speed uniforms differ from the shared writhe-ember shader). The cut-in
	# is a non-freezing left-corner portrait, so motion is calmer than the inferno
	# presets.
	"drive_cutin": {
		"distort_strength": 0.042,
		"lateral_strength": 0.034,
		"jitter_strength": 0.012,
		"bolt_flow_speed": 2.6,
		"flicker_speed": 8.0,
		"pulse_speed": 1.6,
		"breath_amp": 0.20,
		"hot_color": Color(0.58, 1.00, 0.96, 1.0),
		"ember_color": Color(0.04, 0.86, 1.00, 1.0),
		"amethyst_color": Color(1.00, 0.88, 0.36, 1.0),
	},
	# Enraged drive tuning table (perfect / combo-charged drive): punchier flow,
	# faster flicker, hotter core. Same shader, only uniforms change.
	"drive_cutin_enraged": {
		"distort_strength": 0.064,
		"lateral_strength": 0.052,
		"jitter_strength": 0.018,
		"bolt_flow_speed": 3.7,
		"flicker_speed": 11.0,
		"pulse_speed": 2.3,
		"breath_amp": 0.28,
		"hot_color": Color(0.76, 1.00, 0.98, 1.0),
		"ember_color": Color(0.00, 0.74, 1.00, 1.0),
		"amethyst_color": Color(1.00, 0.74, 0.22, 1.0),
	},
	# Shared boss electrocution field (source-agnostic "감전" symptom: Ragnarok
	# Hammer, Lumion thunder orb, and any future electric stun all reuse this).
	# Cyan-white high-voltage identity: high jitter + fast flicker give the buzzy
	# convulsing read; only color/speed uniforms differ from the shared shader.
	"electrocution_field": {
		"distort_strength": 0.050,
		"lateral_strength": 0.042,
		"jitter_strength": 0.022,
		"bolt_flow_speed": 3.2,
		"flicker_speed": 13.0,
		"pulse_speed": 2.2,
		"breath_amp": 0.20,
		"hot_color": Color(0.58, 0.95, 1.00, 1.0),
		"ember_color": Color(0.86, 0.98, 1.00, 1.0),
		"amethyst_color": Color(0.42, 0.66, 1.00, 1.0),
	},
	# Peak / high-intensity tuning (strong sources, enraged bosses): punchier
	# distort, faster flicker, hotter near-white core. Same shader, uniforms only.
	"electrocution_field_peak": {
		"distort_strength": 0.072,
		"lateral_strength": 0.060,
		"jitter_strength": 0.028,
		"bolt_flow_speed": 4.6,
		"flicker_speed": 16.0,
		"pulse_speed": 3.0,
		"breath_amp": 0.30,
		"hot_color": Color(0.80, 1.00, 1.00, 1.0),
		"ember_color": Color(1.00, 1.00, 1.00, 1.0),
		"amethyst_color": Color(0.50, 0.80, 1.00, 1.0),
	},
	# 천사의 주사위 모달 호(arc) 레이어. 성스러운 금-보라 광휘가 천천히 숨쉬는
	# 대기 상태 — 낮은 distort와 느린 flow로 UI 광륜답게 안정적으로 읽힌다.
	"angel_dice_halo": {
		"distort_strength": 0.020,
		"lateral_strength": 0.016,
		"jitter_strength": 0.006,
		"bolt_flow_speed": 0.7,
		"flicker_speed": 3.6,
		"pulse_speed": 0.9,
		"breath_amp": 0.10,
		"hot_color": Color(1.00, 0.96, 0.80, 1.0),
		"ember_color": Color(1.00, 0.84, 0.40, 1.0),
		"amethyst_color": Color(0.72, 0.55, 1.00, 1.0),
	},
	# 퍽 융합 콜드부트 B3 이그니션 크레스트의 용융/열 아지랑이(§5: WRITHE
	# 공유 패밀리 확장 — 일회용 인라인 셰이더 신설 지양 계약). 점등 섀시
	# 아트 자체를 왜곡·재발색하는 additive 쉬머: 골드 용융 코어 + 시안
	# 동기화 액센트, 짧은 크레스트 엔벨로프에 맞춘 중간 flow.
	"cold_boot_ignition_haze": {
		"distort_strength": 0.034,
		"lateral_strength": 0.026,
		"jitter_strength": 0.010,
		"bolt_flow_speed": 2.4,
		"flicker_speed": 7.5,
		"pulse_speed": 1.7,
		"breath_amp": 0.16,
		"hot_color": Color(1.00, 0.80, 0.34, 1.0),
		"ember_color": Color(1.00, 0.90, 0.55, 1.0),
		"amethyst_color": Color(0.30, 0.85, 1.00, 1.0),
	},
	# 부작용 서지 변형(플랜 §4 ignition_surge=적 번짐 tell): 같은 셰이더,
	# 적 시프트 + 강한 distort/flicker만 다르다(uniforms only).
	"cold_boot_ignition_haze_surge": {
		"distort_strength": 0.052,
		"lateral_strength": 0.042,
		"jitter_strength": 0.016,
		"bolt_flow_speed": 3.4,
		"flicker_speed": 11.0,
		"pulse_speed": 2.4,
		"breath_amp": 0.24,
		"hot_color": Color(1.00, 0.42, 0.28, 1.0),
		"ember_color": Color(1.00, 0.62, 0.30, 1.0),
		"amethyst_color": Color(0.55, 0.08, 0.10, 1.0),
	},
	# 주사위가 구르는(rolling) 동안의 서지 변형 — 같은 셰이더, 색은 유지하고
	# flow/flicker/breath만 끌어올려 텀블 리듬에 빛이 요동치게 한다.
	"angel_dice_roll_surge": {
		"distort_strength": 0.042,
		"lateral_strength": 0.036,
		"jitter_strength": 0.014,
		"bolt_flow_speed": 2.6,
		"flicker_speed": 7.5,
		"pulse_speed": 1.8,
		"breath_amp": 0.20,
		"hot_color": Color(1.00, 0.96, 0.80, 1.0),
		"ember_color": Color(1.00, 0.84, 0.40, 1.0),
		"amethyst_color": Color(0.72, 0.55, 1.00, 1.0),
	},
	# 4층 변형 보스 청풍검객 비연 3-피스 모듈러 VFX (청풍 평시 / 혈풍 광폭화 별도 튜닝 테이블).
	# 공용 WritheEmberMaterial 셰이더 재사용: 색·속도·왜곡 uniform만 비연 정체성에 맞춘다.
	"biyeon_azure_vortex": {
		"distort_strength": 0.046,
		"lateral_strength": 0.056,
		"jitter_strength": 0.007,
		"bolt_flow_speed": 3.4,
		"flicker_speed": 6.2,
		"pulse_speed": 1.6,
		"breath_amp": 0.16,
		"hot_color": Color(0.92, 1.00, 0.96, 1.0),
		"ember_color": Color(0.32, 0.92, 0.78, 1.0),
		"amethyst_color": Color(0.14, 0.54, 0.62, 1.0),
	},
	"biyeon_azure_vortex_enraged": {
		"distort_strength": 0.070,
		"lateral_strength": 0.078,
		"jitter_strength": 0.014,
		"bolt_flow_speed": 5.6,
		"flicker_speed": 11.2,
		"pulse_speed": 2.6,
		"breath_amp": 0.24,
		"hot_color": Color(1.00, 0.86, 0.78, 1.0),
		"ember_color": Color(0.98, 0.22, 0.20, 1.0),
		"amethyst_color": Color(0.58, 0.06, 0.16, 1.0),
	},
	"biyeon_wind_veil": {
		"distort_strength": 0.030,
		"lateral_strength": 0.038,
		"jitter_strength": 0.005,
		"bolt_flow_speed": 2.1,
		"flicker_speed": 4.8,
		"pulse_speed": 1.2,
		"breath_amp": 0.16,
		"hot_color": Color(0.95, 1.00, 0.97, 1.0),
		"ember_color": Color(0.42, 0.96, 0.84, 1.0),
		"amethyst_color": Color(0.18, 0.60, 0.68, 1.0),
	},
	"biyeon_wind_veil_enraged": {
		"distort_strength": 0.050,
		"lateral_strength": 0.060,
		"jitter_strength": 0.011,
		"bolt_flow_speed": 3.8,
		"flicker_speed": 9.0,
		"pulse_speed": 2.1,
		"breath_amp": 0.24,
		"hot_color": Color(1.00, 0.88, 0.80, 1.0),
		"ember_color": Color(0.98, 0.24, 0.22, 1.0),
		"amethyst_color": Color(0.62, 0.08, 0.18, 1.0),
	},
	"biyeon_crosswind_arc": {
		"distort_strength": 0.036,
		"lateral_strength": 0.048,
		"jitter_strength": 0.009,
		"bolt_flow_speed": 5.2,
		"flicker_speed": 8.5,
		"pulse_speed": 1.9,
		"breath_amp": 0.10,
		"hot_color": Color(0.94, 1.00, 0.96, 1.0),
		"ember_color": Color(0.36, 0.96, 0.82, 1.0),
		"amethyst_color": Color(0.16, 0.58, 0.66, 1.0),
	},
	"biyeon_crosswind_arc_enraged": {
		"distort_strength": 0.056,
		"lateral_strength": 0.070,
		"jitter_strength": 0.016,
		"bolt_flow_speed": 7.6,
		"flicker_speed": 13.5,
		"pulse_speed": 2.8,
		"breath_amp": 0.16,
		"hot_color": Color(1.00, 0.90, 0.82, 1.0),
		"ember_color": Color(1.00, 0.24, 0.20, 1.0),
		"amethyst_color": Color(0.66, 0.06, 0.14, 1.0),
	},
	# 4층 변형 보스 뇌고장군 우레 3-피스 모듈러 VFX (청금 뇌전 평시 / 적자 폭풍 광폭화 별도 튜닝 테이블).
	# 공용 WritheEmberMaterial 셰이더 재사용: 색·속도·왜곡 uniform만 우레 정체성에 맞춘다.
	"ure_thunder_bolt": {
		"distort_strength": 0.044,
		"lateral_strength": 0.036,
		"jitter_strength": 0.018,
		"bolt_flow_speed": 6.8,
		"flicker_speed": 14.5,
		"pulse_speed": 2.4,
		"breath_amp": 0.14,
		"hot_color": Color(0.98, 1.00, 0.94, 1.0),
		"ember_color": Color(0.46, 0.90, 1.00, 1.0),
		"amethyst_color": Color(0.98, 0.76, 0.26, 1.0),
	},
	"ure_thunder_bolt_enraged": {
		"distort_strength": 0.064,
		"lateral_strength": 0.052,
		"jitter_strength": 0.026,
		"bolt_flow_speed": 9.2,
		"flicker_speed": 19.0,
		"pulse_speed": 3.4,
		"breath_amp": 0.20,
		"hot_color": Color(1.00, 0.92, 0.86, 1.0),
		"ember_color": Color(1.00, 0.24, 0.28, 1.0),
		"amethyst_color": Color(0.62, 0.10, 0.78, 1.0),
	},
	"ure_resonance_arc": {
		"distort_strength": 0.040,
		"lateral_strength": 0.046,
		"jitter_strength": 0.016,
		"bolt_flow_speed": 6.2,
		"flicker_speed": 12.5,
		"pulse_speed": 2.2,
		"breath_amp": 0.16,
		"hot_color": Color(0.96, 1.00, 1.00, 1.0),
		"ember_color": Color(0.38, 0.92, 1.00, 1.0),
		"amethyst_color": Color(1.00, 0.82, 0.30, 1.0),
	},
	"ure_resonance_arc_enraged": {
		"distort_strength": 0.060,
		"lateral_strength": 0.068,
		"jitter_strength": 0.024,
		"bolt_flow_speed": 8.6,
		"flicker_speed": 17.0,
		"pulse_speed": 3.0,
		"breath_amp": 0.22,
		"hot_color": Color(1.00, 0.88, 0.84, 1.0),
		"ember_color": Color(1.00, 0.22, 0.26, 1.0),
		"amethyst_color": Color(0.68, 0.12, 0.72, 1.0),
	},
	"ure_storm_domain": {
		"distort_strength": 0.036,
		"lateral_strength": 0.044,
		"jitter_strength": 0.010,
		"bolt_flow_speed": 3.2,
		"flicker_speed": 7.5,
		"pulse_speed": 1.6,
		"breath_amp": 0.18,
		"hot_color": Color(1.00, 0.96, 0.80, 1.0),
		"ember_color": Color(0.98, 0.78, 0.28, 1.0),
		"amethyst_color": Color(0.24, 0.62, 0.96, 1.0),
	},
	"ure_storm_domain_enraged": {
		"distort_strength": 0.056,
		"lateral_strength": 0.066,
		"jitter_strength": 0.016,
		"bolt_flow_speed": 5.0,
		"flicker_speed": 12.0,
		"pulse_speed": 2.4,
		"breath_amp": 0.25,
		"hot_color": Color(1.00, 0.88, 0.76, 1.0),
		"ember_color": Color(0.98, 0.22, 0.24, 1.0),
		"amethyst_color": Color(0.56, 0.08, 0.68, 1.0),
	},
	# Stage 5 variant boss 잿불무녀 단홍 금줄결계 부적 3-피스 모듈러 VFX 프리셋
	"danhong_talisman_ember": {
		"distort_strength": 0.022,
		"lateral_strength": 0.032,
		"jitter_strength": 0.010,
		"bolt_flow_speed": 2.4,
		"flicker_speed": 7.4,
		"pulse_speed": 1.6,
		"breath_amp": 0.24,
		"hot_color": Color(1.00, 0.96, 0.72, 1.0),
		"ember_color": Color(0.98, 0.44, 0.14, 1.0),
		"amethyst_color": Color(0.62, 0.10, 0.08, 1.0),
	},
	"danhong_talisman_ember_enraged": {
		"distort_strength": 0.034,
		"lateral_strength": 0.048,
		"jitter_strength": 0.018,
		"bolt_flow_speed": 3.8,
		"flicker_speed": 10.8,
		"pulse_speed": 2.3,
		"breath_amp": 0.34,
		"hot_color": Color(1.00, 0.90, 0.54, 1.0),
		"ember_color": Color(1.00, 0.26, 0.10, 1.0),
		"amethyst_color": Color(0.46, 0.04, 0.10, 1.0),
	},
}

static var _shader: Shader = null
static var _screen_clipped_shader: Shader = null


static func prewarm() -> void:
	get_shader()


static func prewarm_screen_clipped() -> void:
	_get_screen_clipped_shader()


static func reset_for_test() -> void:
	_shader = null
	_screen_clipped_shader = null


static func get_shader() -> Shader:
	if _shader != null:
		return _shader
	var shader := Shader.new()
	shader.code = SHADER_CODE
	_shader = shader
	return _shader


static func build_material(preset_name: String = "chaos_cracks") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = get_shader()
	apply_preset(mat, preset_name)
	return mat


static func build_screen_clipped_material(preset_name: String = "chaos_cracks") -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_screen_clipped_shader()
	apply_preset(mat, preset_name)
	return mat


static func apply_preset(mat: ShaderMaterial, preset_name: String) -> void:
	if mat == null:
		return
	if not PRESETS.has(preset_name):
		push_warning("WritheEmberMaterial: unknown preset '%s'" % preset_name)
		return
	var preset: Dictionary = PRESETS[preset_name]
	for key in preset:
		mat.set_shader_parameter(key, preset[key])


static func has_preset(preset_name: String) -> bool:
	return PRESETS.has(preset_name)


static func is_material_using_shader(mat: ShaderMaterial) -> bool:
	return mat != null and (mat.shader == get_shader() or mat.shader == _get_screen_clipped_shader())


static func _get_screen_clipped_shader() -> Shader:
	if _screen_clipped_shader != null:
		return _screen_clipped_shader
	var shader := Shader.new()
	var code := SHADER_CODE.replace(
		"vec2 hash22(vec2 p)",
		SCREEN_CLIP_UNIFORMS + "\nvec2 hash22(vec2 p)"
	)
	code = code.replace("void fragment() {", "void fragment() {\n" + SCREEN_CLIP_FRAGMENT_GUARD)
	# feather 바인딩. 앵커가 사라지면 클립 페이드가 조용히 죽으므로 fail-loud.
	if code.find(SCREEN_CLIP_FADE_ANCHOR) < 0:
		push_error("WritheEmberMaterial: screen-clip fade anchor missing — feather binding lost")
	code = code.replace(SCREEN_CLIP_FADE_ANCHOR, SCREEN_CLIP_FADE_BINDING)
	shader.code = code
	_screen_clipped_shader = shader
	return _screen_clipped_shader
