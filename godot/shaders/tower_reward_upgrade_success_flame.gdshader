shader_type canvas_item;
render_mode blend_add;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;

void fragment() {
	vec4 piece = texture(TEXTURE, UV);
	float wave = sin(UV.x * (18.0 * detail_scale) + UV.y * 11.0 - progress * 34.0);
	float flicker = mix(0.76, 1.0, wave * 0.5 + 0.5);
	float ignition = smoothstep(0.0, 0.16, progress);
	float burst_fade = 1.0 - smoothstep(0.78, 1.0, progress) * 0.58;
	vec3 ember = vec3(1.0, 0.20, 0.035);
	vec3 gold = vec3(1.0, 0.78, 0.20);
	vec3 core = vec3(1.0, 0.96, 0.68);
	vec3 color = mix(ember, gold, clamp(piece.r * 0.82 + progress * 0.25, 0.0, 1.0));
	color = mix(color, core, piece.g * 0.62);
	COLOR = vec4(color, piece.a * envelope * ignition * burst_fade * flicker);
}
