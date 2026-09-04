shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 tint_color : source_color = vec4(0.48, 0.82, 1.0, 1.0);
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float motion_scale : hint_range(0.0, 1.0) = 1.0;
uniform float peak_alpha : hint_range(0.0, 1.0) = 0.32;
uniform float gold_mix : hint_range(0.0, 1.0) = 0.0;
uniform float sweep_bias : hint_range(-6.2832, 6.2832) = -0.65;
// 22-9 강화 축. peak_alpha 는 씰 상한이 걸려 있어 올릴 수 없으므로, 겹당 발광은
// 이 두 축으로 만든다. 기본값은 항등원이라 값을 안 쓰는 재질은 DE-1 과 동일하다.
uniform float light_gain : hint_range(0.0, 4.0) = 1.0;
uniform float bloom_gain : hint_range(0.0, 2.0) = 0.0;

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	vec2 radial = UV - vec2(0.5);
	float radius = length(radial) * 2.0;
	vec2 radial_dir = normalize(radial + vec2(0.0001, 0.0));
	float sweep_phase = sweep_bias + TIME * 3.8 * motion_scale;
	vec2 sweep_dir = vec2(cos(sweep_phase), sin(sweep_phase));
	float gilded_sweep = pow(max(0.0, dot(radial_dir, sweep_dir)), 12.0);
	float shimmer = mix(0.88, 0.76 + gilded_sweep * 0.24, motion_scale);
	// 중심으로 갈수록 두꺼워지는 채움 광. 둘레를 긋지 않고 밝기 겹으로만 쌓는다.
	float inner_bloom = bloom_gain * pow(clamp(1.0 - radius, 0.0, 1.0), 2.4);
	float alpha = texel.a * envelope * peak_alpha * shimmer * tint_color.a;
	alpha = clamp(alpha * light_gain + texel.a * inner_bloom * envelope * tint_color.a, 0.0, 1.0);
	vec3 gold = vec3(1.0, 0.82, 0.42);
	vec3 light_color = mix(tint_color.rgb, gold, clamp(gold_mix + gilded_sweep * 0.22, 0.0, 1.0));
	COLOR = vec4(light_color * (0.82 + gilded_sweep * 0.18 + inner_bloom * 0.35), alpha);
}
