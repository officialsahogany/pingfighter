shader_type canvas_item;
render_mode unshaded, blend_add;

uniform vec4 tint_color : source_color = vec4(0.48, 0.82, 1.0, 1.0);
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float motion_scale : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 texel = texture(TEXTURE, UV);
	float sweep = 0.86 + 0.14 * sin(TIME * 12.0 * motion_scale + UV.x * 9.0 - UV.y * 7.0);
	float alpha = texel.a * envelope * mix(1.0, sweep, motion_scale);
	vec3 light_color = mix(tint_color.rgb, vec3(1.0, 0.92, 0.64), texel.r * 0.36);
	COLOR = vec4(light_color * (0.9 + texel.r * 0.75), alpha * tint_color.a);
}
