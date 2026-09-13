shader_type canvas_item;
render_mode blend_add;

// 금기개함 자개 광택 스윕(피드백25 E2). 함 몸체 텍스처의 알파가 곧 클립이라 몸체 rect 밖으로
// 새지 않는다. Straight RGB: blend_add 가 알파를 한 번만 곱한다(GRT-065). 어두운 자개 위에서도
// 빛이 남도록 밝기 하한(0.35)을 둔다(GRT-047).
uniform float sweep = -1.0;
uniform float band_width : hint_range(0.02, 0.6) = 0.16;
uniform float intensity : hint_range(0.0, 3.0) = 1.0;

void fragment() {
	vec4 pixel = texture(TEXTURE, UV);
	float axis = UV.x * 0.82 + UV.y * 0.38;
	float band = exp(-pow((axis - sweep * 1.2) / band_width, 2.0) * 2.0);
	float hue = fract(axis * 1.6 - sweep * 0.5);
	vec3 rainbow = 0.5 + 0.5 * cos(6.28318 * (hue + vec3(0.0, 0.33, 0.67)));
	float luminance = dot(pixel.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 light = mix(vec3(1.0), rainbow, 0.6) * (0.35 + 0.65 * luminance) * intensity;
	COLOR = vec4(light * COLOR.rgb, pixel.a * band * COLOR.a);
}
