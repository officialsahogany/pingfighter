shader_type canvas_item;
render_mode blend_mix;

uniform float effect_phase = 0.0;
uniform float energy : hint_range(0.0, 1.0) = 1.0;
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
uniform float palette_id : hint_range(0.0, 3.0) = 0.0;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float wave = sin(
		centered.y * (18.0 + palette_id * 3.0) * detail_scale
		+ effect_phase * (4.0 + palette_id)
	);
	vec2 warped_uv = UV + vec2(wave, cos(centered.x * 15.0 - effect_phase * 3.0))
		* 0.012 * energy * detail_scale;
	vec4 piece = texture(TEXTURE, warped_uv);
	vec3 tint = vec3(1.0);
	if (palette_id < 0.5) {
		tint = vec3(1.0, 0.82, 0.90);
	} else if (palette_id < 1.5) {
		tint = vec3(1.0, 0.38, 0.58);
	} else if (palette_id < 2.5) {
		tint = vec3(0.92, 0.30, 0.24);
	} else {
		tint = vec3(1.0, 0.22, 0.60);
	}
	float pulse = mix(0.78, 1.18, 0.5 + 0.5 * sin(effect_phase * 5.0 + palette_id));
	vec3 glow = piece.rgb * tint * pulse + tint * piece.a * 0.18 * energy;
	COLOR = vec4(glow, piece.a * envelope * mix(0.58, 0.92, energy));
}
