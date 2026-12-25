shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Esfera de energia: caroco escuro, redemoinho e borda acesa.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 4.0;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(0.5, 1.0, 0.3, 1.0);
instance uniform float life : hint_range(0.0, 1.0), instance_index(1) = 1.0;
instance uniform float dark : hint_range(0.0, 1.0), instance_index(2) = 0.6;
varying vec3 op;
void vertex() { op = VERTEX; float n = textureLod(noise_tex, VERTEX.xy * 0.9 + TIME * 0.7, 0.0).r - 0.5; VERTEX += NORMAL * n * 0.35 * length(VERTEX); }
void fragment() {
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - f, 1.8);
	float sw = texture(noise_tex, op.xy * 1.4 + vec2(TIME * 0.9, -TIME * 0.6)).r * 0.6 + texture(noise_tex, op.zy * 2.6 - TIME * 0.8).a * 0.4;
	float vein = smoothstep(0.50, 0.75, sw);
	vec3 c = mix(tint.rgb, vec3(1.0), vein * 0.5) * (rim * 1.2 + vein * 0.9) * energy;
	ALBEDO = c * life;
	ALPHA = clamp(dark * f * 1.4, 0.0, 1.0) * life;
}
