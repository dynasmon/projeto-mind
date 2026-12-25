shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, shadows_disabled;
// Caveira em chamas do xama: osso carbonizado, rachaduras em brasa e orbitas acesas (COLOR.b).
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(0.3, 1.0, 0.2, 1.0);
instance uniform float life : hint_range(0.0, 1.0), instance_index(1) = 1.0;
varying vec3 op;
void vertex() { op = VERTEX; }
void fragment() {
	float n = texture(noise_tex, op.xy * 4.0 + op.z * 2.5).r * 0.6 + texture(noise_tex, op.zy * 11.0).a * 0.4;
	float crack = pow(1.0 - abs(texture(noise_tex, vec2(op.x * 5.0 + op.z * 3.5, op.y * 4.2)).g * 2.0 - 1.0), 12.0);
	float f = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.4);
	float flick = 0.82 + 0.18 * sin(TIME * 31.0 + sin(TIME * 13.0) * 2.0);
	ALBEDO = mix(vec3(0.34, 0.31, 0.22), vec3(0.025, 0.03, 0.018), smoothstep(0.34, 0.62, n)) * mix(0.35, 1.0, COLOR.g);
	ROUGHNESS = 0.78; SPECULAR = 0.4;
	AO = COLOR.g; AO_LIGHT_AFFECT = 0.6;
	EMISSION = (tint.rgb * (COLOR.b * 6.0 * flick + crack * 1.5 * flick + f * 1.1) + vec3(1.0, 1.0, 0.8) * COLOR.b * 1.6 * flick) * life;
}
