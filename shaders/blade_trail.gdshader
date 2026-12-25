shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_add;
// Rastro da lamina. UV.x: 0 cauda, 1 ponta do golpe; UV.y: 0 fio, 1 cabo; COLOR.r idade; COLOR.b 1 = a espada ja se soltou do rastro.
uniform sampler2D tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 2.4;
instance uniform vec4 tint : source_color = vec4(0.86, 0.90, 1.0, 1.0);
void fragment() {
	float age = COLOR.r;
	vec4 s = texture(tex, vec2(UV.x * 0.6 + age * 0.25, clamp(UV.y * 0.92 + 0.02, 0.0, 1.0)));
	float tail = smoothstep(0.0, 0.85, UV.x);
	tail *= tail;
	float fade = pow(1.0 - age, 1.6);
	float edge = exp(-UV.y * 26.0);                       // fio branco, bem fino
	float veil = pow(1.0 - UV.y, 2.2);                    // veu que some em direcao ao cabo
	float streak = smoothstep(0.28, 0.85, s.b) * veil;    // riscos na direcao do corte
	float a = edge * 0.95 + veil * 0.20 + streak * 0.42;
	float head = 1.0 - smoothstep(0.70, 1.0, UV.x) * COLOR.b;   // sem a lamina ali, a ponta se desfaz em vez de terminar em linha reta
	a *= tail * head * fade;
	vec3 c = mix(tint.rgb, vec3(1.0), clamp(edge * 0.9, 0.0, 1.0) * (1.0 - age * 0.8));
	ALBEDO = c * energy;
	ALPHA = clamp(a, 0.0, 1.0);
}
