shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_back, depth_draw_opaque, shadows_disabled, fog_disabled;
// Mao do abismo: sombra solida com contorno de tempestade e estrelas mortas por dentro; o antebraco se desfaz em fumaca.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 2.6;
uniform vec3 root_pos = vec3(0.0);        // comeco do antebraco, no espaco da malha
uniform vec3 root_dir = vec3(0.0, 1.0, 0.0);
uniform float root_len = 0.12;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(0.62, 0.30, 1.0, 1.0);
instance uniform float life : hint_range(0.0, 1.0), instance_index(1) = 1.0;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	float along = dot(op - root_pos, root_dir) / root_len;
	float n = texture(noise_tex, op.xy * 2.6 + vec2(0.0, -TIME * 0.35) + op.z).r * 0.6 + texture(noise_tex, op.zy * 6.0 - TIME * 0.2).a * 0.4;
	float cut = min(along, 1.6) * 0.8 + n - 0.55 - (1.0 - life) * 1.7;
	if (cut < 0.0) { discard; }
	float f = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - f, 2.0);
	float crack = pow(1.0 - abs(texture(noise_tex, op.xy * 3.4 + op.z * 2.0).g * 2.0 - 1.0), 9.0);
	float stars = pow(texture(noise_tex, SCREEN_UV * 5.0).a, 14.0) * 5.0;
	vec3 c = tint.rgb * (rim * 1.5 + crack * 0.9 + exp(-cut * 12.0) * 2.4) + mix(tint.rgb, vec3(1.0), 0.6) * (pow(rim, 3.0) * 1.8 + stars * f * 0.5);
	ALBEDO = c * energy * smoothstep(0.0, 0.2, life);
	ALPHA = 0.95 * smoothstep(0.0, 0.12, cut);
}
