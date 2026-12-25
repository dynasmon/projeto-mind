shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, depth_draw_never, shadows_disabled;
// Cacos de vitral: vidro colorido que acende contra a luz, com filete de chumbo nas bordas.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 2.4;
varying vec3 op;
varying flat float sd;
void vertex() { op = VERTEX; sd = fract(float(INSTANCE_ID) * 0.6180339); }
void fragment() {
	vec3 c = sd < 0.34 ? vec3(0.80, 0.03, 0.06) : (sd < 0.62 ? vec3(0.06, 0.14, 0.85) : (sd < 0.82 ? vec3(0.95, 0.48, 0.08) : vec3(0.38, 0.06, 0.62)));
	c = mix(c, COLOR.rgb, 0.45);
	float f = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 1.5);
	float g = texture(noise_tex, op.xz * 1.4 + sd).r;
	float glint = pow(clamp(dot(normalize(NORMAL), normalize(VIEW + vec3(0.3, 0.6, 0.2))), 0.0, 1.0), 40.0);
	ALBEDO = (c * (0.35 + 0.9 * g + 1.6 * f) + vec3(1.0) * (glint * 3.0 + f * 0.5)) * energy * COLOR.a;
	ALPHA = 0.55 * COLOR.a;
}
