shader_type spatial;
render_mode unshaded, blend_add, depth_draw_opaque, cull_back, shadows_disabled;
// Pos-imagem da esquiva: silhueta espectral por fresnel.
uniform float energy = 1.5;
instance uniform vec4 tint : source_color = vec4(0.43, 0.66, 1.0, 1.0);
instance uniform float life = 1.0;
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.7);
	ALBEDO = tint.rgb * energy * (0.10 + f);
	ALPHA = life * life * clamp(0.12 + f, 0.0, 1.0);
}
