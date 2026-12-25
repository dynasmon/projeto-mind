shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_back, depth_draw_never, shadows_disabled, fog_disabled;
// Assombracao: a malha vira fumaca com contorno aceso, orbitas vazias e bordas que se desfazem em ruido.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 1.7;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(0.3, 1.0, 0.2, 1.0);
instance uniform float life : hint_range(0.0, 1.0), instance_index(1) = 1.0;
varying vec3 op;
void vertex() {
	op = VERTEX;
	float n = textureLod(noise_tex, vec2(VERTEX.x * 2.2, VERTEX.y * 1.6 - TIME * 0.55), 0.0).r - 0.5;
	VERTEX += NORMAL * n * 0.030 * (2.0 - life);
}
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 1.7);
	float s = texture(noise_tex, vec2(op.x * 3.0 + op.z * 2.0, op.y * 2.2 - TIME * 0.7)).r * 0.6 + texture(noise_tex, vec2(op.x * 7.0, op.y * 4.0 - TIME * 1.3)).a * 0.4;
	float keep = smoothstep(1.0 - life, 1.0 - life + 0.22, s + 0.30 * life);   // some comido pelo ruido
	float hole = COLOR.b;
	float lit = clamp(dot(normalize(NORMAL), normalize(vec3(-0.25, 0.75, 0.60))), 0.0, 1.0);   // luz falsa: modela testa, macas e dentes
	float veil = (0.05 + 0.80 * lit * lit) * mix(0.65, 1.15, smoothstep(0.36, 0.70, s));
	float ink = pow(COLOR.g, 2.2);
	vec3 c = tint.rgb * (f * 1.1 + veil) * ink * (1.0 - hole);
	ALBEDO = mix(c, vec3(1.0) * f, 0.18 * f) * energy * keep * life;
	ALPHA = clamp(0.42 + 0.50 * max(hole, 1.0 - ink), 0.0, 0.94) * keep * life;
}
