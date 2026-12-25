shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
// Faiscas e brasas: a cor vem da particula.
uniform float energy = 5.0;
void fragment() {
	vec2 q = abs(UV - 0.5) * 2.0;
	float a = (1.0 - smoothstep(0.2, 1.0, q.x)) * (1.0 - smoothstep(0.5, 1.0, q.y));
	ALBEDO = mix(COLOR.rgb, vec3(1.0), a * 0.45) * energy;
	ALPHA = a * COLOR.a;
}
