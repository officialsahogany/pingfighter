shader_type canvas_item;
render_mode blend_add, unshaded;

uniform vec4 cyan_tone : source_color = vec4(0.28, 0.92, 1.0, 1.0);
uniform vec4 violet_tone : source_color = vec4(0.58, 0.24, 0.92, 1.0);
uniform float effect_phase = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 0.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;

void fragment() {
	vec2 centered = UV * 2.0 - 1.0;
	float radius = length(centered * vec2(0.88, 1.12));
	float angle = atan(centered.y, centered.x);
	float ripple = 0.5 + 0.5 * sin(radius * mix(18.0, 28.0, detail_scale) - effect_phase * 0.095 + angle * 2.0);
	float veil = smoothstep(1.08, 0.10, radius) * smoothstep(0.02, 0.32, radius);
	float fracture = pow(max(0.0, sin(angle * 5.0 + radius * 13.0 - effect_phase * 0.035)), 12.0);
	vec3 tone = mix(violet_tone.rgb, cyan_tone.rgb, ripple);
	float alpha = (veil * (0.035 + ripple * 0.055) + fracture * 0.035) * envelope;
	COLOR = vec4(tone * alpha, alpha);
}
