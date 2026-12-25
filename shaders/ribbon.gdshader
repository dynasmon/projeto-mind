shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Rastro de projeteis: UV.x 0 cauda -> 1 ponta, UV.y largura.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 3.4;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(1.0, 0.2, 0.3, 1.0);
instance uniform float life : hint_range(0.0, 1.0), instance_index(1) = 1.0;
void fragment() {
	float y = abs(UV.y - 0.5) * 2.0;
	float n = texture(noise_tex, vec2(UV.x * 0.8 - TIME * 1.1, UV.y * 0.4)).r;
	float core = smoothstep(0.30, 0.0, y), veil = pow(1.0 - y, 1.6);
	float a = (core + veil * (0.25 + 0.9 * smoothstep(0.35, 0.8, n))) * pow(UV.x, 1.4);
	ALBEDO = mix(tint.rgb, vec3(1.0), core * UV.x * 0.8) * energy;
	ALPHA = clamp(a, 0.0, 1.0) * life;
}
