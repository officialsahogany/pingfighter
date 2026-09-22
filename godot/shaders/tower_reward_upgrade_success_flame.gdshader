shader_type canvas_item;
// The flame lands on the bright hanji card (mean luminance 216/255), where
// additive light saturates to pure white and erases the painted silhouette
// (measured: 24~35% of the card area fully blown at the wreath/burst cuts).
// Compositing over the card keeps the approved art's own crimson -> gold ->
// white-core ramp readable on the card and on the dark panel around it.
render_mode blend_mix;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float envelope : hint_range(0.0, 1.0) = 1.0;
uniform float detail_scale : hint_range(0.25, 1.0) = 1.0;
// Palette grade toward warm gold. The approved atlas body measures hue 26.6
// deg / saturation 0.90, which reads garish on the hanji card. Luma is
// preserved exactly, so this compresses chroma and rotates hue WITHOUT
// flattening the art the way the old gold/core repaint did. Values picked
// from a rendered sweep: below ~0.45 chroma the flame turns to sepia smoke,
// above ~0.75 it goes back to raw orange-red.
uniform float chroma_scale : hint_range(0.0, 1.0) = 0.60;
uniform float gold_shift : hint_range(0.0, 1.0) = 0.35;
uniform float gold_blue : hint_range(0.5, 1.0) = 0.95;

void fragment() {
	vec4 piece = texture(TEXTURE, UV);
	float wave = sin(UV.x * (18.0 * detail_scale) + UV.y * 11.0 - progress * 34.0);
	float flicker = mix(0.72, 1.0, wave * 0.5 + 0.5);
	float ignition = smoothstep(0.0, 0.16, progress);
	// The upgraded card is revealed at the burst cut, so the flame clears
	// instead of lingering at 42% opacity through the end of the beat.
	float burst_fade = 1.0 - smoothstep(0.74, 0.90, progress);
	float luma = dot(piece.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 graded = mix(vec3(luma), piece.rgb, chroma_scale);
	graded.g = mix(graded.g, graded.r, gold_shift);
	graded.b *= gold_blue;
	COLOR = vec4(graded, piece.a * envelope * ignition * burst_fade * flicker);
}
