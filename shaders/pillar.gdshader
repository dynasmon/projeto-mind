shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Coluna de luz (cilindro aberto, UV.y 0 no alto): estrias que sobem ou descem, nucleo quente e base que explode.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float energy = 2.1;
instance uniform vec4 tint : source_color, instance_index(0) = vec4(0.7, 0.8, 1.0, 1.0);
instance uniform float life : hint_range(0.0, 1.0), instance_index(1) = 1.0;
instance uniform float fall : instance_index(2) = 1.0;       // 0..1 frente descendo do ceu
instance uniform float flow : instance_index(3) = 1.6;       // sentido e velocidade das estrias
instance uniform float hard : instance_index(4) = 0.5;       // 0 neblina, 1 laser
void fragment() {
	float f = pow(clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), mix(1.2, 3.0, hard));
	float s1 = texture(noise_tex, vec2(UV.x * 3.0, UV.y * 0.35 + TIME * flow * 0.55)).r;
	float s2 = texture(noise_tex, vec2(UV.x * 7.0 + 0.3, UV.y * 0.8 + TIME * flow)).a;
	float st = smoothstep(0.30, 0.85, s1 * 0.6 + s2 * 0.4);
	float vis = smoothstep(fall, fall - 0.05, UV.y);
	float head = exp(-abs(UV.y - fall) * 26.0) * step(fall, 0.999);
	float top = smoothstep(0.0, 0.30, UV.y);
	float a = f * (0.22 + 0.95 * st) * mix(0.55, 1.0, smoothstep(0.55, 1.0, UV.y)) * top;
	a = (a * vis + head * f * 1.5) * life;
	a *= smoothstep(0.6, 3.2, -VERTEX.z);              // nao cega a camera quando ela fica dentro da coluna
	float core = pow(f, 4.0) * hard;
	ALBEDO = mix(tint.rgb, vec3(1.0), clamp(core * 0.8 + st * 0.18, 0.0, 1.0)) * energy * (0.6 + core);
	ALPHA = clamp(a, 0.0, 1.0) * tint.a;
}
