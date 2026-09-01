extends RefCounted

# Venom Mist keeps its dark smoke body in MIX blending. The separate host owns
# the additive wisps and particles; putting this silhouette in ADD would erase
# the visual identity on a bright playfield (GRT-047).

const SHADER_CODE := """
shader_type canvas_item;
render_mode blend_mix, unshaded;

uniform float elapsed = 0.0;
uniform float intensity : hint_range(0.0, 1.0) = 1.0;
uniform float drift_phase = 0.0;
uniform vec4 shadow_color : source_color = vec4(0.015, 0.055, 0.035, 1.0);
uniform vec4 body_color : source_color = vec4(0.055, 0.30, 0.15, 1.0);
uniform vec4 acid_color : source_color = vec4(0.68, 1.0, 0.22, 1.0);

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), u.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

void fragment() {
	vec2 uv = UV;
	float slow = elapsed * 0.16 + drift_phase;
	float coarse = value_noise(uv * 3.2 + vec2(slow, -slow * 0.67));
	float fine = value_noise(uv * 8.5 + vec2(-slow * 1.7, slow * 1.2));
	uv.x += sin(uv.y * 10.0 + elapsed * 0.72 + drift_phase) * 0.018;
	uv.y += (coarse - 0.5) * 0.035 + sin(uv.x * 7.0 - elapsed * 0.43) * 0.012;
	uv = clamp(uv, vec2(0.0), vec2(1.0));
	vec4 texel = texture(TEXTURE, uv);
	float luminance = dot(texel.rgb, vec3(0.299, 0.587, 0.114));
	float body_mix = smoothstep(0.12, 0.72, luminance + coarse * 0.16);
	float acid_mix = smoothstep(0.58, 0.98, luminance + fine * 0.12);
	vec3 color = mix(shadow_color.rgb, body_color.rgb, body_mix);
	color = mix(color, acid_color.rgb, acid_mix * 0.48);
	float breath = 0.82 + 0.18 * sin(elapsed * 1.9 + drift_phase * 2.0);
	float alpha = texel.a * intensity * breath * (0.74 + coarse * 0.26);
	COLOR = vec4(color * COLOR.rgb, alpha * COLOR.a);
}
"""

static var _shader: Shader = null


static func prewarm() -> void:
	_get_shader()


static func build_material(drift_phase: float = 0.0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = _get_shader()
	material.set_shader_parameter("drift_phase", drift_phase)
	return material


static func is_ready() -> bool:
	return _get_shader() != null


static func is_material_using_shader(material: Material) -> bool:
	return material is ShaderMaterial and (material as ShaderMaterial).shader == _get_shader()


static func _get_shader() -> Shader:
	if _shader == null:
		_shader = Shader.new()
		_shader.code = SHADER_CODE
	return _shader
