shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Onda de choque: anel que refrata o que esta' atras e deixa um fio de luz. Quad plano (UV) deitado ou de frente.
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(1.0);
instance uniform float k : hint_range(0.0, 1.0), instance_index(1) = 0.5;   // 0 nasce, 1 chegou ao raio total
instance uniform float force : instance_index(2) = 1.0;
instance uniform float pure : hint_range(0.0, 1.0), instance_index(3) = 0.0;
void fragment() {
	vec2 p = (UV - 0.5) * 2.0; float r = length(p);
	float R = k * 0.94, w = mix(0.05, 0.11, k);
	float band = exp(-pow((r - R) / w, 2.0));
	float fade = pow(1.0 - k, 0.8);
	if (band * fade < 0.004 || r > 1.0) { discard; }
	vec2 dir = p / max(r, 1e-3);
	float side = (r - R) / w;
	vec3 vd = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(dir.x, 0.0, dir.y, 0.0)).xyz);
	vec2 off = vec2(vd.x, -vd.y) * side * band * 0.030 * force * fade;
	vec3 bg = vec3(textureLod(screen, SCREEN_UV - off * 0.8, 0.0).r, textureLod(screen, SCREEN_UV - off, 0.0).g, textureLod(screen, SCREEN_UV - off * 1.25, 0.0).b);
	float n = texture(noise_tex, vec2(atan(p.y, p.x) / TAU * 3.0, r * 0.6 - k)).r;
	float edge = exp(-pow((r - R - w * 0.35) / (w * 0.22), 2.0));
	ALBEDO = bg + mix(tint.rgb, vec3(1.0), edge * 0.5 * (1.0 - pure)) * (edge * mix(1.9, 0.9, pure) + band * 0.35 * n) * fade * tint.a;
	ALPHA = clamp(band * 2.2, 0.0, 1.0);
}
