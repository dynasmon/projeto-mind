shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_opaque, shadows_disabled, fog_disabled;
// Vazio do portal: vortice em camadas que se abre de uma fenda ate' preencher o arco. UV2 = posicao em metros (x, y).
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec4 tint : source_color = vec4(0.4, 0.5, 1.0, 1.0);
uniform float energy = 1.0;
uniform float open : hint_range(0.0, 1.0) = 1.0;
uniform float surge : hint_range(0.0, 1.0) = 0.0;     // alguem esta' atravessando
uniform vec2 eye = vec2(0.0, 1.95);
void fragment() {
	vec2 m = UV2;
	vec2 view = (inverse(MODEL_NORMAL_MATRIX) * (INV_VIEW_MATRIX * vec4(-VIEW, 0.0)).xyz).xy;
	vec3 col = vec3(0.0); float t = TIME;
	float edge = COLOR.r;                              // 0 no aro, 1 no meio
	for (int i = 0; i < 4; i++) {
		float dz = float(i) * 0.42;
		vec2 p = (m - eye) + view * dz * 0.8;
		p.x *= 1.35;
		float r = length(p), a = atan(p.y, p.x) + 1.9 / (r + 0.35) + t * (0.55 - 0.08 * float(i));
		vec2 q = vec2(a / TAU * 3.0, log(r + 0.12) * 0.9 + t * (0.16 + 0.05 * float(i)));
		float n = texture(noise_tex, q).r * 0.6 + texture(noise_tex, q * vec2(2.0, 2.3) + 0.4).a * 0.4;
		float arm = smoothstep(0.46, 0.86, n) * (1.0 - float(i) * 0.20);
		float fil = pow(1.0 - abs(n * 2.0 - 1.0), 9.0);
		vec3 c = mix(tint.rgb * vec3(0.55, 0.45, 0.9), mix(tint.rgb, vec3(1.0), 0.35), arm);
		col += c * (arm * 0.62 + fil * 0.55) * smoothstep(0.05, 0.75, r) / (1.0 + float(i) * 0.5);
	}
	col = col * col * 1.35;                            // contraste: bracos acesos sobre o vazio
	float rim = exp(-edge * 9.0);
	float flick = texture(noise_tex, vec2(m.y * 0.35 + t * 0.4, m.x * 0.3 - t * 0.2)).g;
	col += mix(tint.rgb, vec3(1.0), 0.55) * rim * (0.9 + 1.3 * flick) + tint.rgb * surge * (0.35 + rim * 1.6);
	// abre de uma fenda vertical que rasga o ar
	float n2 = texture(noise_tex, vec2(m.y * 0.22, t * 0.15)).r - 0.5;
	float half_w = mix(-0.05, 1.75, open * open) + n2 * 0.30 * (1.0 - open);
	float d = half_w - abs(m.x);
	if (d < 0.0) { discard; }
	float tear = exp(-d * 14.0) * (1.0 - smoothstep(0.92, 1.0, open));
	col += mix(tint.rgb, vec3(1.0), 0.8) * tear * 2.6;
	ALBEDO = col * energy * mix(0.35, 1.0, open);
	ALPHA = 1.0;
}
