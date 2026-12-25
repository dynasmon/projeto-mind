shader_type canvas_item;
// Portao da tela de dificuldade: vortice atras do arco de ferro. O mesmo desenho do portal da praca, em 2D.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec2 size = vec2(300.0, 480.0);
uniform float spring = 226.0;             // altura onde o arco comeca a curvar
uniform float ratio = 0.84;
uniform vec4 tint : source_color = vec4(0.4, 0.6, 1.0, 1.0);
uniform float focus : hint_range(0.0, 1.0) = 0.0;
void fragment() {
	vec2 p = UV * size;
	float h = size.x * 0.5, R = ratio * size.x, x = abs(p.x - h), up = max(0.0, spring - p.y);
	float edge = R - length(vec2(x + R - h, up));
	float mask = smoothstep(0.0, 1.5, edge);
	vec2 m = (p - vec2(h, spring + size.y * 0.10)) / size.x * vec2(3.0, 2.2);
	vec3 col = vec3(0.0); float t = TIME * mix(0.35, 1.0, focus);
	for (int i = 0; i < 3; i++) {
		float k = float(i), r = length(m) * (1.0 + k * 0.22), a = atan(m.y, m.x) + 1.9 / (r + 0.35) + t * (0.55 - 0.1 * k);
		vec2 q = vec2(a / TAU * 3.0, log(r + 0.12) * 0.9 + t * (0.16 + 0.05 * k));
		float n = texture(noise_tex, q).r * 0.6 + texture(noise_tex, q * vec2(2.0, 2.3) + 0.4).a * 0.4;
		float arm = smoothstep(0.46, 0.86, n), fil = pow(1.0 - abs(n * 2.0 - 1.0), 9.0);
		col += mix(tint.rgb * vec3(0.55, 0.45, 0.9), mix(tint.rgb, vec3(1.0), 0.35), arm) * (arm * 0.55 + fil * 0.5) * smoothstep(0.05, 0.75, r) / (1.0 + k * 0.6);
	}
	col += mix(tint.rgb, vec3(1.0), 0.4) * exp(-edge / 9.0) * (0.35 + 0.65 * focus);
	col *= mix(0.30, 1.05, focus);
	col = mix(vec3(dot(col, vec3(0.3, 0.55, 0.15))) * 0.8, col, mix(0.55, 1.0, focus));
	COLOR = vec4(col, mask * mix(0.92, 1.0, focus) * smoothstep(size.y, size.y * 0.86, p.y) * COLOR.a);
}
