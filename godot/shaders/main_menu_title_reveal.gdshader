shader_type canvas_item;
render_mode unshaded;

uniform sampler2D plate_texture : filter_nearest, repeat_disable;
uniform sampler2D frame_texture : filter_nearest, repeat_disable;
uniform sampler2D title_texture : filter_nearest, repeat_disable;
uniform float reveal_progress : hint_range(0.0, 1.0) = 0.0;
varying vec4 layer_modulate;

void vertex() {
	layer_modulate = COLOR;
}

// Match the offline RGBA-over-opaque bake, including its 8-bit rounding.
// The no_logo source does not contain the retained gold frame either.
vec3 over_opaque(vec3 below, vec4 above) {
	return floor(mix(below, above.rgb, above.a) * 255.0 + 0.5) / 255.0;
}

float title_growth(vec2 pixel) {
	if (reveal_progress <= 0.0) { return 0.0; }
	if (reveal_progress >= 1.0) { return 1.0; }
	// Fixed source coordinates, never a cropped/repositioned title. The gold
	// RGB stays intact as an irregular, soft front travels bottom to top.
	float fibers = sin(pixel.x * 0.17 + sin(pixel.y * 0.11) * 2.0)
		+ 0.45 * sin(pixel.x * 0.61 + pixel.y * 0.23);
	float height = (290.0 - pixel.y + fibers * 6.0) / 233.0;
	float front = mix(-0.16, 1.16, reveal_progress);
	return smoothstep(height - 0.10, height + 0.10, front);
}

vec3 compose_pixel(ivec2 pixel, ivec2 dimensions) {
	pixel = clamp(pixel, ivec2(0), dimensions - ivec2(1));
	vec3 plate = texelFetch(plate_texture, pixel, 0).rgb;
	vec4 frame = texelFetch(frame_texture, pixel, 0);
	vec4 title = texelFetch(title_texture, pixel, 0);
	title.a *= title_growth(vec2(pixel) + vec2(0.5));
	return over_opaque(over_opaque(plate, frame), title);
}

void fragment() {
	ivec2 dimensions = textureSize(title_texture, 0);
	vec2 point = UV * vec2(dimensions) - vec2(0.5);
	ivec2 pixel = ivec2(floor(point));
	vec2 weight = fract(point);
	// Composite source texels BEFORE filtering, as the baked plate does.
	// Filtering the three layers independently changes antialiased edges.
	vec3 upper = mix(compose_pixel(pixel, dimensions), compose_pixel(pixel + ivec2(1, 0), dimensions), weight.x);
	vec3 lower = mix(compose_pixel(pixel + ivec2(0, 1), dimensions), compose_pixel(pixel + ivec2(1, 1), dimensions), weight.x);
	COLOR = vec4(mix(upper, lower, weight.y), 1.0) * layer_modulate;
}
