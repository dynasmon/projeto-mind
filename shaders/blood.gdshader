shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled, depth_draw_opaque;
// Gotas e fios de sangue: espesso, quase negro, com reflexo molhado.
uniform float glow = 0.0;
void fragment() {
	vec2 q = (UV - 0.5) * 2.0;
	float r = length(q * vec2(1.0, mix(1.0, 0.92, UV.y)));
	if (r > 1.0 || COLOR.a < 0.03) { discard; }
	vec3 n = normalize(vec3(q, sqrt(max(1.0 - r * r, 0.0)) + 0.15));
	NORMAL = n;
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 0.10; SPECULAR = 0.9; METALLIC = 0.0;
	EMISSION = COLOR.rgb * glow;
}
